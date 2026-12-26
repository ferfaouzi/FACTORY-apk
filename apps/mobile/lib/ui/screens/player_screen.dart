import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';

import '../../core/app_state.dart';
import '../../core/i18n.dart';
import '../../data/database.dart';
import '../widgets/common.dart';

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen(this.jobId, {super.key});
  final String jobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final job = ref
        .watch(jobsProvider)
        .value
        ?.where((j) => j.id == jobId)
        .firstOrNull;
    final path = job?.outputPath;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('preview'))),
      body: job == null || path == null || !File(path).existsSync()
          ? EmptyState(Icons.videocam_off, context.tr('videoMissing'))
          : Column(
              children: [
                Expanded(child: _Player(File(path), key: ValueKey(path))),
                if (job.preview)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      context.tr('previewNote'),
                      textAlign: TextAlign.center,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: ShareButtons(job),
                  ),
              ],
            ),
    );
  }
}

class _Player extends StatefulWidget {
  const _Player(this.file, {super.key});
  final File file;

  @override
  State<_Player> createState() => _PlayerState();
}

class _PlayerState extends State<_Player> {
  late final _controller = VideoPlayerController.file(widget.file);

  /// Le partage et les autorisations passent devant l'application sans la
  /// fermer : la vidéo doit s'arrêter derrière.
  late final AppLifecycleListener _lifecycle;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onInactive: () => unawaited(_controller.pause()),
    );
    unawaited(_open());
  }

  Future<void> _open() async {
    try {
      await _controller.initialize();
      await _controller.setLooping(true);
      await _controller.play();
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return EmptyState(
        Icons.error_outline,
        '${context.tr('errPlayer')}\n$_error',
      );
    }
    if (!_controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio,
              child: GestureDetector(
                onTap: _toggle,
                child: VideoPlayer(_controller),
              ),
            ),
          ),
        ),
        VideoProgressIndicator(_controller, allowScrubbing: true),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, v, _) => IconButton.filled(
            tooltip: context.tr(v.isPlaying ? 'pause' : 'play'),
            onPressed: _toggle,
            icon: Icon(v.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        ),
      ],
    );
  }

  void _toggle() => unawaited(
    _controller.value.isPlaying ? _controller.pause() : _controller.play(),
  );
}

class ShareButtons extends ConsumerWidget {
  const ShareButtons(this.job, {super.key});
  final RenderJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Wrap(
    spacing: 8,
    runSpacing: 8,
    alignment: WrapAlignment.center,
    children: [
      FilledButton.icon(
        key: const Key('share'),
        onPressed: () => guard(context, () async {
          final db = ref.read(databaseProvider);
          final project = await db.project(job.projectId);
          final result = await SharePlus.instance.share(
            ShareParams(
              files: [XFile(job.outputPath!, mimeType: 'video/mp4')],
              text: '${project.description}\n${project.hashtags}'.trim(),
            ),
          );
          // Android dit quelle application a été choisie, pas si la vidéo a
          // été publiée : le journal ne prétend rien de plus.
          await db.audit('share_${result.status.name}', job.id);
        }),
        icon: const Icon(Icons.share),
        label: Text(context.tr('shareTiktok')),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final ok = await guard(context, () async {
            if (!await Gal.hasPermission() && !await Gal.requestPermission()) {
              return false;
            }
            await Gal.putVideo(job.outputPath!);
            return true;
          });
          if (context.mounted && ok != null) {
            toast(context, ok ? 'savedGallery' : 'errGallery');
          }
        },
        icon: const Icon(Icons.save_alt),
        label: Text(context.tr('saveGallery')),
      ),
    ],
  );
}
