import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../../domain/quality.dart';
import '../../domain/scene_models.dart';
import '../../domain/subtitles.dart';
import '../../providers/content_provider.dart';
import '../../render/caption_painter.dart';
import '../widgets/category_picker.dart';
import '../widgets/common.dart';
import '../widgets/llm_confirm.dart';
import '../widgets/scene_editor.dart';
import 'exports_screen.dart';
import 'library_screen.dart';

class ProjectScreen extends ConsumerWidget {
  const ProjectScreen(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(projectProvider(id));
    final scenes = ref.watch(scenesProvider(id)).value;
    final value = project.value;
    if (value == null || scenes == null) {
      return Scaffold(
        appBar: AppBar(),
        body: project.isLoading || scenes == null && value != null
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(Icons.search_off, context.tr('noResult')),
      );
    }
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: ContentText(value.title, maxLines: 1),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              for (final (icon, key) in const [
                (Icons.description, 'tabScript'),
                (Icons.view_carousel, 'tabStoryboard'),
                (Icons.movie_edit, 'tabMontage'),
                (Icons.fact_check, 'tabQuality'),
              ])
                Tab(icon: Icon(icon), text: context.tr(key)),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _ScriptTab(value, scenes),
            _StoryboardTab(value, scenes),
            _MontageTab(value, scenes),
            _QualityTab(value),
          ],
        ),
      ),
    );
  }
}

// Scénario -------------------------------------------------------------------

class _ScriptTab extends ConsumerWidget {
  const _ScriptTab(this.project, this.scenes);
  final Project project;
  final List<Scene> scenes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final alternatives = (jsonDecode(project.altTitlesJson) as List)
        .cast<String>();
    Future<void> save(ProjectsCompanion c) => db.updateProject(project.id, c);
    return ListView(
      key: const PageStorageKey('script'),
      padding: pagePadding,
      children: [
        AutoSaveField(
          key: const ValueKey('title'),
          label: context.tr('videoTitle'),
          value: project.title,
          maxLines: 3,
          onSave: (v) async {
            final t = v.trim();
            if (t.isNotEmpty && t.length <= 300) {
              await save(ProjectsCompanion(title: Value(t)));
            }
          },
        ),
        if (alternatives.isNotEmpty)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(context.tr('altTitles')),
            children: [
              for (final (i, t) in alternatives.indexed)
                ListTile(
                  title: ContentText(t),
                  trailing: const Icon(Icons.swap_vert),
                  // Échange avec le titre actuel, pour ne rien perdre.
                  onTap: () => save(
                    ProjectsCompanion(
                      title: Value(t),
                      altTitlesJson: Value(
                        jsonEncode([...alternatives]..[i] = project.title),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        gap,
        CategoryPicker(
          selected: project.categoryId,
          onChanged: (id) => save(ProjectsCompanion(categoryId: Value(id))),
        ),
        gap,
        AutoSaveField(
          key: const ValueKey('description'),
          label: context.tr('description'),
          value: project.description,
          maxLines: 5,
          onSave: (v) => save(ProjectsCompanion(description: Value(v))),
        ),
        gap,
        AutoSaveField(
          key: const ValueKey('hashtags'),
          label: context.tr('hashtags'),
          value: project.hashtags,
          maxLines: 2,
          onSave: (v) => save(ProjectsCompanion(hashtags: Value(v))),
        ),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(
                  text: '${project.description}\n${project.hashtags}'.trim(),
                ),
              );
              if (context.mounted) toast(context, 'copied');
            },
            icon: const Icon(Icons.copy),
            label: Text(context.tr('copyPost')),
          ),
        ),
        SectionTitle(context.tr('fullScript')),
        for (final s in scenes) ...[
          Text(
            '${context.tr('scene', s.position + 1)} · '
            '${(s.durationMs / 1000).toStringAsFixed(1)} s',
          ),
          const SizedBox(height: 6),
          AutoSaveField(
            key: ValueKey('narration_${s.id}'),
            label: context.tr('narration'),
            value: s.narration,
            maxLines: 4,
            onSave: (v) =>
                db.updateScene(s, ScenesCompanion(narration: Value(v))),
          ),
          const SizedBox(height: 8),
          AutoSaveField(
            key: ValueKey('caption_${s.id}'),
            label: context.tr('caption'),
            value: s.caption,
            maxLines: 3,
            onSave: (v) =>
                db.updateScene(s, ScenesCompanion(caption: Value(v))),
          ),
          const SizedBox(height: 18),
        ],
      ],
    );
  }
}

// Storyboard -----------------------------------------------------------------

class _StoryboardTab extends ConsumerWidget {
  const _StoryboardTab(this.project, this.scenes);
  final Project project;
  final List<Scene> scenes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final media = {
      for (final m in ref.watch(mediaProvider).value ?? const <MediaAsset>[])
        m.id: m,
    };
    final total = scenes.fold(0, (t, s) => t + s.durationMs) / 1000;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${context.tr('totalDuration')} : ${total.toStringAsFixed(1)} s',
                ),
              ),
              FilledButton.tonalIcon(
                key: const Key('addScene'),
                onPressed: () => db.addScene(project.id),
                icon: const Icon(Icons.add),
                label: Text(context.tr('addScene')),
              ),
            ],
          ),
        ),
        // Frise : chaque scène occupe une largeur proportionnelle à sa durée.
        if (scenes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                for (final s in scenes)
                  Expanded(
                    flex: s.durationMs,
                    child: Container(
                      height: 26,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${s.position + 1}',
                        overflow: TextOverflow.clip,
                        maxLines: 1,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: ReorderableListView.builder(
            padding: pagePadding,
            itemCount: scenes.length,
            onReorderItem: (from, to) => db.moveScene(project.id, from, to),
            itemBuilder: (context, i) {
              final s = scenes[i];
              return Padding(
                key: ValueKey(s.id),
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: ListTile(
                    leading: MediaThumb(media[s.visualId]),
                    title: ContentText(
                      s.caption.isEmpty
                          ? context.tr('scene', i + 1)
                          : s.caption,
                      maxLines: 2,
                    ),
                    subtitle: Text(
                      [
                        context.tr('scene', i + 1),
                        '${(s.durationMs / 1000).toStringAsFixed(1)} s',
                        if (s.voiceId != null) context.tr('voice'),
                      ].join(' · '),
                    ),
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      builder: (_) =>
                          SceneEditor(projectId: project.id, sceneId: s.id),
                    ),
                    trailing: PopupMenuButton<String>(
                      tooltip: context.tr('actions'),
                      onSelected: (action) async {
                        if (action == 'delete') {
                          final yes = await confirm(
                            context,
                            title: context.tr('deleteScene'),
                            body: s.caption,
                            action: context.tr('delete'),
                          );
                          if (yes) await db.deleteScene(s);
                          return;
                        }
                        final ContentProvider? provider = action == 'offline'
                            ? templateProvider
                            : await confirmLlm(context, ref);
                        if (provider == null || !context.mounted) return;
                        await guard(
                          context,
                          () => ref
                              .read(studioProvider)
                              .regenerateScene(project, s, provider),
                        );
                      },
                      itemBuilder: (context) => [
                        for (final (value, key) in const [
                          ('offline', 'regenOffline'),
                          ('ai', 'regenAi'),
                          ('delete', 'delete'),
                        ])
                          PopupMenuItem(
                            value: value,
                            child: Text(context.tr(key)),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// Montage --------------------------------------------------------------------

class _MontageTab extends ConsumerWidget {
  const _MontageTab(this.project, this.scenes);
  final Project project;
  final List<Scene> scenes;

  static const _colors = [
    0xFFFFFFFF,
    0xFFFFD23F,
    0xFF4ADE80,
    0xFF60A5FA,
    0xFFF472B6,
    0xFFFF5A5F,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final m = MontageSettings.parse(project.montageJson);
    final media = {
      for (final a in ref.watch(mediaProvider).value ?? const <MediaAsset>[])
        a.id: a,
    };
    final active = ref.watch(activeRenderProvider);
    final jobs = (ref.watch(jobsProvider).value ?? const <RenderJob>[])
        .where((j) => j.projectId == project.id)
        .toList();
    Future<void> save(MontageSettings value) => db.updateProject(
      project.id,
      ProjectsCompanion(montageJson: Value(value.encode())),
    );

    Future<void> render({required bool preview}) async {
      final job = await guard(
        context,
        () => ref
            .read(activeRenderProvider.notifier)
            .start(project.id, preview: preview),
      );
      if (job?.status == 'done' && context.mounted) {
        context.push('/player/${job!.id}');
      }
    }

    Widget palette(
      String label,
      int selected,
      ValueChanged<int> onPick,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Wrap(
          children: [
            for (final c in _colors)
              IconButton(
                tooltip: '#${c.toRadixString(16).substring(2).toUpperCase()}',
                onPressed: () => onPick(c),
                icon: CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.black,
                  child: CircleAvatar(
                    radius: 13,
                    backgroundColor: Color(c),
                    child: c == selected
                        ? const Icon(Icons.check, size: 16, color: Colors.black)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    );

    final sample = scenes.where((s) => s.caption.trim().isNotEmpty).firstOrNull;
    final size = Size(m.format.width.toDouble(), m.format.height.toDouble());
    return ListView(
      key: const PageStorageKey('montage'),
      padding: pagePadding,
      children: [
        if (active != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    '${context.tr('rendering')} ${(active.progress * 100).round()} %',
                  ),
                  gap,
                  LinearProgressIndicator(value: active.progress),
                  gap,
                  OutlinedButton.icon(
                    key: const Key('cancelRender'),
                    onPressed: () =>
                        ref.read(activeRenderProvider.notifier).cancel(),
                    icon: const Icon(Icons.stop),
                    label: Text(context.tr('cancel')),
                  ),
                  Text(
                    context.tr('renderKeepOpen'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else ...[
          FilledButton.icon(
            key: const Key('export'),
            onPressed: scenes.isEmpty ? null : () => render(preview: false),
            icon: const Icon(Icons.movie_creation),
            label: Text(
              context.tr(
                jobs.firstOrNull?.status == 'interrupted' ||
                        jobs.firstOrNull?.status == 'cancelled'
                    ? 'resumeExport'
                    : 'exportMp4',
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('renderPreview'),
            onPressed: scenes.isEmpty ? null : () => render(preview: true),
            icon: const Icon(Icons.preview),
            label: Text(context.tr('quickPreview')),
          ),
        ],
        if (jobs.isNotEmpty) ...[
          gap,
          JobTile(jobs.first, title: project.title),
        ],
        SectionTitle(context.tr('format')),
        Choices(
          values: VideoFormat.values,
          selected: m.format,
          label: (f) => f.label,
          onSelected: (f) => save(m.copyWith(format: f)),
        ),
        gap,
        Choices(
          values: const [24, 25, 30, 60],
          selected: m.fps,
          label: (f) => '$f FPS',
          onSelected: (f) => save(m.copyWith(fps: f)),
        ),
        SectionTitle(context.tr('captions')),
        if (sample != null)
          Center(
            child: SizedBox(
              height: 320,
              child: AspectRatio(
                aspectRatio: size.aspectRatio,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (media[sample.visualId]?.kind == 'image')
                        Image.file(
                          File(media[sample.visualId]!.path),
                          fit: BoxFit.cover,
                          cacheWidth: 500,
                          errorBuilder: (_, _, _) =>
                              const ColoredBox(color: Colors.black54),
                        )
                      else
                        const ColoredBox(color: Color(0xFF3A2A70)),
                      FittedBox(
                        child: CustomPaint(
                          size: size,
                          painter: _CaptionPreview(m, sample),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Text(
          context.tr('safeZoneNote'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        gap,
        Choices(
          values: CaptionPosition.values,
          selected: m.captionPosition,
          label: (v) => context.tr('position_${v.name}'),
          onSelected: (v) => save(m.copyWith(captionPosition: v)),
        ),
        LabeledSlider(
          label: context.tr('textSize'),
          value: m.captionSize,
          min: 0.6,
          max: 1.6,
          divisions: 10,
          onChanged: (v) => save(m.copyWith(captionSize: v)),
        ),
        palette(
          context.tr('textColor'),
          m.captionColor,
          (c) => save(m.copyWith(captionColor: c)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('activeWord')),
          value: m.activeWord,
          onChanged: (v) => save(m.copyWith(activeWord: v)),
        ),
        if (m.activeWord)
          palette(
            context.tr('highlightColor'),
            m.highlightColor,
            (c) => save(m.copyWith(highlightColor: c)),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.tr('captionBox')),
          value: m.captionBox,
          onChanged: (v) => save(m.copyWith(captionBox: v)),
        ),
        AutoSaveField(
          key: const ValueKey('watermark'),
          label: context.tr('watermark'),
          helper: context.tr('watermarkHelp'),
          value: m.watermark,
          onSave: (v) async {
            final latest = MontageSettings.parse(
              (await db.project(project.id)).montageJson,
            );
            await save(latest.copyWith(watermark: v));
          },
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final (name, build) in [('srt', toSrt), ('vtt', toVtt)])
              TextButton.icon(
                onPressed: () => guard(context, () async {
                  final file = File(
                    p.join(
                      ref.read(rootDirProvider).path,
                      'exports',
                      'subtitles_${project.id.substring(0, 8)}.$name',
                    ),
                  );
                  await file.parent.create(recursive: true);
                  await file.writeAsString(build(scenes));
                  await SharePlus.instance.share(
                    ShareParams(files: [XFile(file.path)]),
                  );
                }),
                icon: const Icon(Icons.subtitles),
                label: Text(
                  '${context.tr('shareSubtitles')} ${name.toUpperCase()}',
                ),
              ),
          ],
        ),
        SectionTitle(context.tr('music')),
        Text(
          context.tr('musicNote'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        gap,
        Choices<MusicBed?>(
          values: MusicBed.values,
          selected: m.musicAssetId == null ? m.music : null,
          label: (b) => context.tr('music_${b!.name}'),
          onSelected: (b) =>
              save(m.copyWith(music: b, musicAssetId: () => null)),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            final a = await pickMedia(context, ref, kinds: {'audio'});
            if (a != null) await save(m.copyWith(musicAssetId: () => a.id));
          },
          icon: const Icon(Icons.library_music),
          label: Text(
            media[m.musicAssetId]?.name ?? context.tr('importedMusic'),
          ),
        ),
        LabeledSlider(
          label: context.tr('musicVolume'),
          value: m.musicVolume,
          min: 0,
          max: 1,
          onChanged: (v) => save(m.copyWith(musicVolume: v)),
        ),
      ],
    );
  }
}

class _CaptionPreview extends CustomPainter {
  _CaptionPreview(this.settings, this.scene);
  final MontageSettings settings;
  final Scene scene;

  @override
  void paint(Canvas canvas, Size size) => CaptionPainter(settings).paint(
    canvas,
    size,
    text: scene.caption,
    text2: scene.caption2,
    activeWord: settings.activeWord ? 0 : null,
  );

  @override
  bool shouldRepaint(_CaptionPreview old) =>
      old.settings.encode() != settings.encode() || old.scene != scene;
}

// Contrôle qualité -----------------------------------------------------------

class _QualityTab extends ConsumerStatefulWidget {
  const _QualityTab(this.project);
  final Project project;

  @override
  ConsumerState<_QualityTab> createState() => _QualityTabState();
}

class _QualityTabState extends ConsumerState<_QualityTab> {
  QualityResult? _result;
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ListView(
      padding: pagePadding,
      children: [
        FilledButton.icon(
          key: const Key('analyze'),
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  final r = await guard(
                    context,
                    () => ref
                        .read(renderServiceProvider)
                        .analyze(widget.project.id),
                  );
                  if (!mounted) return;
                  setState(() {
                    _busy = false;
                    _result = r ?? _result;
                  });
                },
          icon: const Icon(Icons.fact_check),
          label: Text(context.tr('analyze')),
        ),
        gap,
        Text(
          context.tr('qualityDisclaimer'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (_busy) ...[gap, const LinearProgressIndicator()],
        if (result != null) ...[
          SectionTitle(
            '${context.tr('score')} : ${result.score.round()} / 100',
          ),
          for (final level in Level.values.reversed)
            for (final f in result.findings.where((f) => f.level == level))
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    switch (level) {
                      Level.good => Icons.check_circle,
                      Level.warning => Icons.warning_amber,
                      Level.problem => Icons.error,
                    },
                    color: switch (level) {
                      Level.good => Colors.green,
                      Level.warning => Colors.amber.shade700,
                      Level.problem => Colors.red,
                    },
                  ),
                  title: Text(context.tr(f.key, f.detail)),
                  trailing: f.fix == FixTarget.none
                      ? null
                      : TextButton(
                          onPressed: () =>
                              DefaultTabController.of(context)
                                  .animateTo(f.fix.index - 1),
                          child: Text(context.tr('fix')),
                        ),
                ),
              ),
        ],
      ],
    );
  }
}
