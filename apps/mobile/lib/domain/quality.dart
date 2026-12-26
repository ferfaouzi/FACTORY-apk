import 'dart:convert';
import 'dart:ui';

import '../data/database.dart';
import '../render/caption_painter.dart';
import '../render/video_renderer.dart';
import 'scene_models.dart';
import 'text_tools.dart';

enum Level { good, warning, problem }

/// Écran où corriger le point signalé.
enum FixTarget { none, script, storyboard, montage }

class Finding {
  const Finding(
    this.level,
    this.key, {
    this.detail = '',
    this.fix = FixTarget.none,
  });
  final Level level;

  /// Clé de traduction ; « {x} » y est remplacé par [detail].
  final String key;
  final String detail;
  final FixTarget fix;

  Map<String, dynamic> toJson() => {
    'level': level.name,
    'key': key,
    'detail': detail,
    'fix': fix.name,
  };
}

class QualityResult {
  const QualityResult(this.findings);
  final List<Finding> findings;

  /// 100 moins 6 par avertissement et 15 par problème.
  double get score => findings
      .fold<double>(
        100,
        (s, f) =>
            s -
            switch (f.level) {
              Level.good => 0,
              Level.warning => 6,
              Level.problem => 15,
            },
      )
      .clamp(0, 100)
      .toDouble();

  String encode() => jsonEncode(findings);
}

/// Contrôle avant publication. [audio] vient de la dernière vidéo exportée ;
/// sans export, l'audio n'est pas noté et le rapport le dit.
QualityResult analyzeProject({
  required Project project,
  required List<Scene> scenes,
  required Map<String, MediaAsset> media,
  AudioMeasure? audio,
}) {
  final f = <Finding>[];
  final settings = MontageSettings.parse(project.montageJson);
  if (scenes.isEmpty) {
    return const QualityResult([
      Finding(Level.problem, 'qNoScenes', fix: FixTarget.storyboard),
    ]);
  }

  final first = scenes.first;
  if (first.caption.trim().isEmpty && first.narration.trim().isEmpty) {
    f.add(const Finding(Level.problem, 'qHookMissing', fix: FixTarget.script));
  } else if (first.durationMs > 3000) {
    f.add(
      Finding(
        Level.warning,
        'qHookLong',
        detail: (first.durationMs / 1000).toStringAsFixed(1),
        fix: FixTarget.storyboard,
      ),
    );
  } else {
    f.add(const Finding(Level.good, 'qHookOk'));
  }

  final painter = CaptionPainter(settings);
  final size = Size(
    settings.format.width.toDouble(),
    settings.format.height.toDouble(),
  );
  String list(Iterable<Scene> s) => s.map((e) => e.position + 1).join(', ');
  void each(bool Function(Scene) test, Level level, String key, FixTarget fix) {
    final hit = scenes.where(test);
    if (hit.isNotEmpty) f.add(Finding(level, key, detail: list(hit), fix: fix));
  }

  each(
    (s) => '${s.caption} ${s.narration}'.contains(RegExp(r'\[[^\]]+\]')),
    Level.problem,
    'qPlaceholder',
    FixTarget.script,
  );
  each(
    (s) => painter.overflows(s.caption, s.caption2, size),
    Level.problem,
    'qOverflow',
    FixTarget.script,
  );
  // Au-delà de 3 mots par seconde, la lecture devient difficile.
  each(
    (s) => wordCount(s.caption) / (s.durationMs / 1000) > 3,
    Level.warning,
    'qReadFast',
    FixTarget.storyboard,
  );
  each(
    (s) {
      final image = s.visualId == null || media[s.visualId]?.kind == 'image';
      return image && s.durationMs > 8000;
    },
    Level.warning,
    'qStatic',
    FixTarget.storyboard,
  );
  each(
    (s) => s.visualId == null,
    Level.warning,
    'qNoVisual',
    FixTarget.montage,
  );

  final seen = <String>{};
  final repeated = scenes.where(
    (s) => s.caption.trim().isNotEmpty && !seen.add(normalize(s.caption)),
  );
  if (repeated.isNotEmpty) {
    f.add(
      Finding(
        Level.warning,
        'qRepeated',
        detail: list(repeated),
        fix: FixTarget.script,
      ),
    );
  }

  final ratio = _contrast(settings.captionColor, 0xFF000000);
  f.add(
    ratio >= 4.5
        ? const Finding(Level.good, 'qContrastOk')
        : Finding(
            Level.warning,
            'qContrast',
            detail: ratio.toStringAsFixed(1),
            fix: FixTarget.montage,
          ),
  );

  final total = scenes.fold(0, (t, s) => t + s.durationMs) / 1000;
  if (total > 180) {
    f.add(
      Finding(
        Level.warning,
        'qTooLong',
        detail: total.round().toString(),
        fix: FixTarget.storyboard,
      ),
    );
  } else if (total < 5) {
    f.add(
      Finding(
        Level.warning,
        'qTooShort',
        detail: total.round().toString(),
        fix: FixTarget.storyboard,
      ),
    );
  } else {
    f.add(Finding(Level.good, 'qDurationOk', detail: total.round().toString()));
  }

  final hasVoice = scenes.any(
    (s) => s.voiceId != null || SceneEdit.parse(s.editJson).keepAudio,
  );
  if (!hasVoice) {
    f.add(const Finding(Level.warning, 'qNoVoice', fix: FixTarget.montage));
  }
  if (audio == null) {
    f.add(const Finding(Level.warning, 'qNotRendered', fix: FixTarget.montage));
  } else {
    final mean = audio.meanDb, max = audio.maxDb;
    if (mean == null || mean < -50) {
      f.add(const Finding(Level.warning, 'qSilent', fix: FixTarget.montage));
    } else if (mean < -30) {
      f.add(
        Finding(
          Level.warning,
          'qQuiet',
          detail: mean.toStringAsFixed(1),
          fix: FixTarget.montage,
        ),
      );
    } else if (max != null && max > -0.1) {
      f.add(
        Finding(
          Level.warning,
          'qClipping',
          detail: max.toStringAsFixed(1),
          fix: FixTarget.montage,
        ),
      );
    } else {
      f.add(Finding(Level.good, 'qVolumeOk', detail: mean.toStringAsFixed(1)));
    }
    if (audio.silences.isNotEmpty && (mean ?? -99) >= -50) {
      f.add(
        Finding(
          Level.warning,
          'qSilences',
          detail: '${audio.silences.length}',
          fix: FixTarget.montage,
        ),
      );
    }
  }

  if (project.description.trim().isEmpty) {
    f.add(
      const Finding(Level.warning, 'qNoDescription', fix: FixTarget.script),
    );
  }
  final tags = RegExp(r'#\S+').allMatches(project.hashtags).length;
  if (tags == 0 || tags > 8) {
    f.add(
      Finding(
        Level.warning,
        'qHashtags',
        detail: '$tags',
        fix: FixTarget.script,
      ),
    );
  }

  final foreign = {
    for (final s in scenes) ?s.visualId,
    for (final s in scenes) ?s.voiceId,
    ?settings.musicAssetId,
  }.map((id) => media[id]).where((m) => m != null && m.source == 'import');
  if (foreign.isNotEmpty) {
    f.add(Finding(Level.warning, 'qRights', detail: '${foreign.length}'));
  }
  return QualityResult(f);
}

double _contrast(int a, int b) {
  final x = Color(a).computeLuminance(), y = Color(b).computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}
