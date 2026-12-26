import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../domain/quality.dart';
import '../domain/scene_models.dart';
import '../render/ffmpeg_runner.dart';
import '../render/video_renderer.dart';
import 'database.dart';

/// Lance les rendus, un seul à la fois, et consigne leur état réel.
class RenderService {
  RenderService(this.db, this.runner, this.cacheDir, this.exportDir);
  final AppDatabase db;
  final FfmpegRunner runner;
  final Directory cacheDir;
  final Directory exportDir;

  VideoRenderer? _active;
  bool get busy => _active != null;

  Future<RenderJob> render(
    String projectId, {
    bool preview = false,
    void Function(double)? onProgress,
  }) async {
    if (busy) throw const RenderException('errRenderBusy');
    final renderer = _active = VideoRenderer(
      runner,
      Directory(
        p.join(cacheDir.path, '$projectId${preview ? '_preview' : ''}'),
      ),
    );
    try {
      final project = await db.project(projectId);
      final scenes = await db.scenesOf(projectId);
      final settings = MontageSettings.parse(project.montageJson);
      final media = await db.mediaById({
        for (final s in scenes) ...[?s.visualId, ?s.voiceId],
        ?settings.musicAssetId,
      });
      final job = await db
          .into(db.renderJobs)
          .insertReturning(
            RenderJobsCompanion.insert(
              projectId: projectId,
              status: 'running',
              preview: Value(preview),
            ),
          );
      final output = File(
        p.join(exportDir.path, 'ViralFactory_${job.id.substring(0, 8)}.mp4'),
      );
      try {
        await renderer.render(
          scenes: scenes,
          media: media,
          settings: settings,
          output: output,
          preview: preview,
          onProgress: onProgress,
        );
        final digest = await sha256.bind(output.openRead()).first;
        await _finish(
          job,
          RenderJobsCompanion(
            status: const Value('done'),
            progress: const Value(1),
            outputPath: Value(output.path),
            outputBytes: Value(await output.length()),
            sha256: Value('$digest'),
          ),
        );
        if (!preview) {
          await db.updateProject(
            projectId,
            const ProjectsCompanion(status: Value('ready')),
          );
        }
      } on RenderCancelled {
        await _finish(
          job,
          const RenderJobsCompanion(status: Value('cancelled')),
        );
      } catch (e) {
        await _finish(
          job,
          RenderJobsCompanion(
            status: const Value('failed'),
            error: Value('$e'),
          ),
        );
        rethrow;
      }
      return await (db.select(
        db.renderJobs,
      )..where((j) => j.id.equals(job.id))).getSingle();
    } finally {
      _active = null;
    }
  }

  Future<void> cancel() async => _active?.cancel();

  Future<void> _finish(RenderJob job, RenderJobsCompanion values) =>
      (db.update(db.renderJobs)..where((j) => j.id.equals(job.id))).write(
        values.copyWith(updatedAt: Value(DateTime.now())),
      );

  Future<void> deleteJob(RenderJob job) async {
    await (db.delete(db.renderJobs)..where((j) => j.id.equals(job.id))).go();
    if (job.outputPath case final path?) {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    }
  }

  Future<QualityResult> analyze(String projectId) async {
    final project = await db.project(projectId);
    final scenes = await db.scenesOf(projectId);
    final settings = MontageSettings.parse(project.montageJson);
    final media = await db.mediaById({
      for (final s in scenes) ...[?s.visualId, ?s.voiceId],
      ?settings.musicAssetId,
    });
    final last =
        await (db.select(db.renderJobs)
              ..where(
                (j) =>
                    j.projectId.equals(projectId) &
                    j.status.equals('done') &
                    j.preview.equals(false),
              )
              ..orderBy([(j) => OrderingTerm.desc(j.createdAt)])
              ..limit(1))
            .getSingleOrNull();
    // Une vidéo plus ancienne que les dernières modifications ne compte pas.
    final fresh =
        last?.outputPath != null &&
        File(last!.outputPath!).existsSync() &&
        !project.updatedAt.isAfter(
          last.updatedAt.add(const Duration(seconds: 2)),
        );
    final result = analyzeProject(
      project: project,
      scenes: scenes,
      media: media,
      audio: fresh ? await measureAudio(runner, last.outputPath!) : null,
    );
    await db
        .into(db.qualityReports)
        .insert(
          QualityReportsCompanion.insert(
            projectId: projectId,
            score: result.score,
            findingsJson: result.encode(),
          ),
        );
    return result;
  }
}
