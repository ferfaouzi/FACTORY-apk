import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../domain/scene_models.dart';
import '../../providers/content_provider.dart';
import '../../render/synth.dart';
import '../../render/video_renderer.dart';
import '../screens/library_screen.dart';
import 'common.dart';

/// Réglages complets d'une scène : média, voix, durée, mouvement, réalisation.
class SceneEditor extends ConsumerStatefulWidget {
  const SceneEditor({
    super.key,
    required this.projectId,
    required this.sceneId,
  });
  final String projectId;
  final String sceneId;

  @override
  ConsumerState<SceneEditor> createState() => _SceneEditorState();
}

class _SceneEditorState extends ConsumerState<SceneEditor> {
  bool _recording = false;
  bool _busy = false;

  /// Valeur affichée pendant le glissement, enregistrée au relâchement.
  double? _seconds;

  late final _voice = ref.read(voiceProvider);

  @override
  void dispose() {
    if (_recording) _voice.cancelRecording();
    super.dispose();
  }

  Future<void> _attachVoice(Scene scene, MediaAsset asset) async {
    final db = ref.read(databaseProvider);
    final length = await mediaDuration(ref.read(runnerProvider), asset.path);
    // La scène s'allonge si la voix est plus longue, pour ne pas la couper.
    final needed = (length?.inMilliseconds ?? 0) + 300;
    await db.updateScene(
      scene,
      ScenesCompanion(
        voiceId: Value(asset.id),
        durationMs: Value(
          needed > scene.durationMs ? needed : scene.durationMs,
        ),
      ),
    );
  }

  Future<void> _synthesize(Scene scene, String language) async {
    setState(() => _busy = true);
    final settings = ref.read(settingsProvider).value ?? const {};
    await guard(context, () async {
      final text = scene.narration.trim();
      if (text.isEmpty) throw const ProviderException('errNoNarration');
      await _attachVoice(
        scene,
        await _voice.synthesize(
          text,
          language: language,
          rate: settings.number('tts_rate', 0.5),
          pitch: settings.number('tts_pitch', 1),
        ),
      );
    });
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _record(Scene scene) async {
    if (!_recording) {
      final ok = await guard(context, () async {
        await _voice.startRecording();
        return true;
      });
      if (ok == true && mounted) setState(() => _recording = true);
      return;
    }
    setState(() => _recording = false);
    final name = context.tr('voiceOf', scene.position + 1);
    await guard(
      context,
      () async => _attachVoice(scene, await _voice.stopRecording(name)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scene = ref
        .watch(scenesProvider(widget.projectId))
        .value
        ?.where((s) => s.id == widget.sceneId)
        .firstOrNull;
    final project = ref.watch(projectProvider(widget.projectId)).value;
    if (scene == null || project == null) return const SizedBox(height: 80);
    final db = ref.read(databaseProvider);
    final media = {
      for (final m in ref.watch(mediaProvider).value ?? const <MediaAsset>[])
        m.id: m,
    };
    final edit = SceneEdit.parse(scene.editJson);
    final direction = SceneDirection.parse(scene.directionJson);
    final visual = media[scene.visualId], voice = media[scene.voiceId];
    Future<void> save(ScenesCompanion c) => db.updateScene(scene, c);
    Future<void> saveEdit(SceneEdit e) =>
        save(ScenesCompanion(editJson: Value(e.encode())));
    Future<void> saveDirection(String field, String value) async {
      // Relire la scène : un autre champ a pu être enregistré entre-temps.
      final latest = (await db.scenesOf(project.id))
          .firstWhere((s) => s.id == scene.id);
      final map = SceneDirection.parse(latest.directionJson).toMap();
      await save(
        ScenesCompanion(
          directionJson: Value(
            SceneDirection.fromMap({...map, field: value}).encode(),
          ),
        ),
      );
    }

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: ListView(
        padding: pagePadding.copyWith(
          bottom: 32 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          Text(
            context.tr('scene', scene.position + 1),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SectionTitle(context.tr('visual')),
          Row(
            children: [
              MediaThumb(visual, size: 84),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.tonalIcon(
                      key: const Key('chooseVisual'),
                      onPressed: () async {
                        final a = await pickMedia(
                          context,
                          ref,
                          kinds: {'image', 'video'},
                        );
                        if (a != null) {
                          await save(ScenesCompanion(visualId: Value(a.id)));
                        }
                      },
                      icon: const Icon(Icons.perm_media),
                      label: Text(context.tr('chooseVisual')),
                    ),
                    if (visual != null)
                      TextButton(
                        onPressed: () =>
                            save(const ScenesCompanion(visualId: Value(null))),
                        child: Text(context.tr('removeVisual')),
                      )
                    else
                      Text(
                        context.tr('noVisualNote'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (visual?.kind == 'video') ...[
            AutoSaveField(
              key: const ValueKey('trim'),
              label: context.tr('trimStart'),
              value: '${edit.trimStartMs / 1000}',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onSave: (v) async {
                final s = double.tryParse(v.replaceAll(',', '.'));
                if (s != null && s >= 0) {
                  await saveEdit(
                    edit.copyWith(trimStartMs: (s * 1000).round()),
                  );
                }
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(context.tr('keepAudio')),
              value: edit.keepAudio,
              onChanged: (v) => saveEdit(edit.copyWith(keepAudio: v)),
            ),
          ],
          SectionTitle(context.tr('duration')),
          Text('${(_seconds ?? scene.durationMs / 1000).toStringAsFixed(1)} s'),
          Slider(
            value: (_seconds ?? scene.durationMs / 1000).clamp(0.5, 30),
            min: 0.5,
            max: 30,
            divisions: 59,
            onChanged: (v) => setState(() => _seconds = v),
            onChangeEnd: (v) async {
              await save(
                ScenesCompanion(durationMs: Value((v * 1000).round())),
              );
              if (mounted) setState(() => _seconds = null);
            },
          ),
          SectionTitle(context.tr('voice')),
          if (voice != null)
            MediaTile(
              voice,
              trailing: IconButton(
                tooltip: context.tr('delete'),
                onPressed: () =>
                    save(const ScenesCompanion(voiceId: Value(null))),
                icon: const Icon(Icons.close),
              ),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: _busy || _recording
                    ? null
                    : () => _synthesize(scene, project.language),
                icon: const Icon(Icons.record_voice_over),
                label: Text(context.tr('ttsVoice')),
              ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _record(scene),
                icon: Icon(_recording ? Icons.stop : Icons.mic),
                label: Text(context.tr(_recording ? 'recordStop' : 'record')),
              ),
              OutlinedButton.icon(
                onPressed: _busy || _recording
                    ? null
                    : () async {
                        final a = await pickMedia(
                          context,
                          ref,
                          kinds: {'audio'},
                        );
                        if (a != null) await _attachVoice(scene, a);
                      },
                icon: const Icon(Icons.audio_file),
                label: Text(context.tr('importAudio')),
              ),
            ],
          ),
          if (_busy) const LinearProgressIndicator(),
          if (project.language == 'tn')
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                context.tr('tunisianVoiceNote'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          LabeledSlider(
            label: context.tr('voiceVolume'),
            value: edit.voiceVolume,
            min: 0,
            max: 2,
            onChanged: (v) => saveEdit(edit.copyWith(voiceVolume: v)),
          ),
          SectionTitle(context.tr('text')),
          AutoSaveField(
            key: const ValueKey('narration'),
            label: context.tr('narration'),
            value: scene.narration,
            maxLines: 4,
            onSave: (v) => save(ScenesCompanion(narration: Value(v))),
          ),
          gap,
          AutoSaveField(
            key: const ValueKey('caption'),
            label: context.tr('caption'),
            value: scene.caption,
            maxLines: 3,
            onSave: (v) => save(ScenesCompanion(caption: Value(v))),
          ),
          gap,
          AutoSaveField(
            key: const ValueKey('caption2'),
            label: context.tr('caption2'),
            value: scene.caption2,
            maxLines: 3,
            onSave: (v) => save(ScenesCompanion(caption2: Value(v))),
          ),
          SectionTitle(context.tr('soundEffect')),
          Choices(
            values: const ['', ...soundEffects],
            selected: soundEffects.contains(direction.sfx) ? direction.sfx : '',
            label: (s) => context.tr(s.isEmpty ? 'none' : 'sfx_$s'),
            onSelected: (s) => saveDirection('sfx', s),
          ),
          SectionTitle(context.tr('motion')),
          Choices(
            values: Motion.values,
            selected: edit.motion,
            label: (m) => context.tr('motion_${m.name}'),
            onSelected: (m) => saveEdit(edit.copyWith(motion: m)),
          ),
          if (scene.position > 0) ...[
            SectionTitle(context.tr('transition')),
            Choices(
              values: SceneTransition.values,
              selected: edit.transition,
              label: (t) => context.tr('transition_${t.name}'),
              onSelected: (t) => saveEdit(edit.copyWith(transition: t)),
            ),
          ],
          SectionTitle(context.tr('imageSettings')),
          LabeledSlider(
            label: context.tr('crop'),
            value: edit.zoom,
            min: 1,
            max: 3,
            onChanged: (v) => saveEdit(edit.copyWith(zoom: v)),
          ),
          LabeledSlider(
            label: context.tr('brightness'),
            value: edit.brightness,
            min: -0.4,
            max: 0.4,
            onChanged: (v) => saveEdit(edit.copyWith(brightness: v)),
          ),
          LabeledSlider(
            label: context.tr('contrast'),
            value: edit.contrast,
            min: 0.5,
            max: 1.5,
            onChanged: (v) => saveEdit(edit.copyWith(contrast: v)),
          ),
          LabeledSlider(
            label: context.tr('saturation'),
            value: edit.saturation,
            min: 0,
            max: 2,
            onChanged: (v) => saveEdit(edit.copyWith(saturation: v)),
          ),
          OutlinedButton.icon(
            onPressed: () =>
                saveEdit(edit.copyWith(rotation: (edit.rotation + 1) % 4)),
            icon: const Icon(Icons.rotate_right),
            label: Text('${context.tr('rotate')} (${edit.rotation * 90}°)'),
          ),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.tr('directionNotes')),
            children: [
              for (final f in SceneDirection.fields)
                if (f != 'sfx')
                  Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 8),
                    child: AutoSaveField(
                      key: ValueKey('dir_$f'),
                      label: context.tr('dir_$f'),
                      value: direction.toMap()[f]!,
                      maxLines: 4,
                      onSave: (v) => saveDirection(f, v),
                    ),
                  ),
            ],
          ),
        ],
      ),
    );
  }
}
