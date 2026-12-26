@Timeout(Duration(minutes: 8))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:viral_factory/data/media_service.dart';
import 'package:viral_factory/data/render_service.dart';
import 'package:viral_factory/data/studio.dart';
import 'package:viral_factory/domain/subtitles.dart';
import 'package:viral_factory/render/ffmpeg_runner.dart';

import 'helpers.dart';

/// Rend l'exemple tunisien avec le vrai FFmpeg de la machine.
/// EXAMPLE_OUT=dossier conserve la vidéo et les sous-titres.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('exemple tunisien : MP4 vertical H.264/AAC de 30 s', () async {
    await loadCairo();
    final keep = Platform.environment['EXAMPLE_OUT'];
    final root = await Directory.systemTemp.createTemp('vf_example');
    addTearDown(() => root.delete(recursive: true));
    final db = memoryDatabase();
    addTearDown(db.close);
    final media = MediaService(db, Directory(p.join(root.path, 'media')));
    final renders = RenderService(
      db,
      ProcessRunner(),
      Directory(p.join(root.path, 'cache')),
      Directory(p.join(root.path, 'exports')),
    );
    final id = await Studio(db, media).createTunisianExample();
    final progress = <double>[];
    final job = await renders.render(id, onProgress: progress.add);
    expect(job.status, 'done');
    expect(progress.last, 1);
    expect(progress.length, greaterThan(10));

    final probe = await Process.run('ffprobe', [
      '-v', 'error', '-show_streams', '-show_format', '-of', 'json', //
      job.outputPath!,
    ]);
    final info = jsonDecode(probe.stdout as String) as Map;
    final video = (info['streams'] as List).firstWhere(
      (s) => s['codec_type'] == 'video',
    );
    final audio = (info['streams'] as List).firstWhere(
      (s) => s['codec_type'] == 'audio',
    );
    expect([video['codec_name'], audio['codec_name']], ['h264', 'aac']);
    expect([video['width'], video['height']], [720, 1280]);
    expect(video['nb_frames'], '900');
    expect(double.parse(info['format']['duration']), closeTo(30, 0.1));

    final report = await renders.analyze(id);
    expect(report.findings.map((f) => f.key), contains('qVolumeOk'));

    if (keep != null) {
      await Directory(keep).create(recursive: true);
      await File(job.outputPath!).copy(p.join(keep, 'exemple-tunisien.mp4'));
      final scenes = await db.scenesOf(id);
      await File(p.join(keep, 'exemple.srt')).writeAsString(toSrt(scenes));
      await File(p.join(keep, 'quality.json')).writeAsString(report.encode());
    }
  });
}
