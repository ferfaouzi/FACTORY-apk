@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:viral_factory/data/database.dart';
import 'package:viral_factory/data/media_service.dart';
import 'package:viral_factory/data/render_service.dart';
import 'package:viral_factory/domain/scene_models.dart';
import 'package:viral_factory/render/ffmpeg_runner.dart';
import 'package:viral_factory/render/illustrations.dart';
import 'package:viral_factory/render/video_renderer.dart';

import 'helpers.dart';

/// Rendus réels, avec le FFmpeg de la machine et des médias synthétiques.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late AppDatabase db;
  late MediaService media;
  late RenderService renders;

  setUpAll(loadCairo);
  setUp(() async {
    root = await Directory.systemTemp.createTemp('vf_render');
    db = memoryDatabase();
    media = MediaService(db, Directory(p.join(root.path, 'media')));
    renders = RenderService(
      db,
      ProcessRunner(),
      Directory(p.join(root.path, 'cache')),
      Directory(p.join(root.path, 'exports')),
    );
  });
  tearDown(() async {
    await db.close();
    await root.delete(recursive: true);
  });

  Future<String> ffmpeg(String name, List<String> args) async {
    final path = p.join(root.path, name);
    final r = await Process.run('ffmpeg', ['-v', 'error', '-y', ...args, path]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return path;
  }

  Future<String> project(
    List<ScenesCompanion> scenes, [
    MontageSettings settings = const MontageSettings(),
  ]) => db.createProject(
    ProjectsCompanion.insert(title: 't', montageJson: Value(settings.encode())),
    scenes,
  );

  ScenesCompanion scene(
    int ms, {
    String caption = '',
    String? visual,
    String? voice,
    SceneEdit edit = const SceneEdit(motion: Motion.none),
  }) => ScenesCompanion(
    durationMs: Value(ms),
    caption: Value(caption),
    visualId: Value(visual),
    voiceId: Value(voice),
    editJson: Value(edit.encode()),
  );

  Future<List<int>> pixels(String video, double at) async {
    final r = await Process.run('ffmpeg', [
      '-v', 'error', '-ss', '$at', '-i', video, '-frames:v', '1', //
      '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-',
    ], stdoutEncoding: null);
    return r.stdout as List<int>;
  }

  test('vidéo avec son, voix, musique, toutes les transitions', () async {
    final clip = await media.import(
      await ffmpeg('clip.mp4', [
        '-f', 'lavfi', '-i', 'testsrc2=s=640x360:d=3:r=25', //
        '-f', 'lavfi', '-i', 'sine=440:d=3', '-shortest',
      ]),
    );
    final voice = await media.import(
      await ffmpeg('voice.wav', ['-f', 'lavfi', '-i', 'sine=300:d=1']),
    );
    expect([clip.kind, voice.kind], ['video', 'audio']);
    final id = await project(
      [
        scene(
          1000,
          visual: clip.id,
          edit: const SceneEdit(
            motion: Motion.panLeft,
            keepAudio: true,
            trimStartMs: 500,
            rotation: 1,
            zoom: 1.5,
            saturation: 0,
          ),
        ),
        for (final t in SceneTransition.values)
          scene(
            800,
            caption: 'مرحبا ${t.name}',
            voice: voice.id,
            edit: SceneEdit(transition: t),
          ),
        // Plus longue que le clip : la dernière image est prolongée.
        scene(4000, visual: clip.id),
      ],
      const MontageSettings(
        music: MusicBed.nostalgia,
        format: VideoFormat.square,
      ),
    );
    final job = await renders.render(id, preview: true);
    expect(job.status, 'done');
    final duration = await mediaDuration(ProcessRunner(), job.outputPath!);
    expect(duration!.inMilliseconds, closeTo(9000, 120));
    final audio = await measureAudio(ProcessRunner(), job.outputPath!);
    expect(audio.meanDb, greaterThan(-40));
  });

  test('le sous-titre est visible dès le premier mot', () async {
    final id = await project([scene(3000, caption: 'المشكلة بسيطة برشا')]);
    final job = await renders.render(id, preview: true);
    final rgb = await pixels(job.outputPath!, 0.5);
    var yellow = 0;
    for (var i = 0; i + 2 < rgb.length; i += 3) {
      if (rgb[i] > 200 && rgb[i + 1] > 160 && rgb[i + 2] < 120) yellow++;
    }
    expect(yellow, greaterThan(100));
  });

  test('annulation, puis reprise à partir des scènes terminées', () async {
    final art = await media.addIllustration(Illustration.boss, 'x');
    final id = await project([
      for (var i = 0; i < 4; i++)
        scene(2000, visual: art.id, caption: 'scène $i'),
    ]);
    final cancelled = await renders.render(
      id,
      onProgress: (v) {
        if (v > 0.4) renders.cancel();
      },
    );
    expect(cancelled.status, 'cancelled');
    expect(cancelled.outputPath, isNull);
    final kept = Directory(p.join(root.path, 'cache', id))
        .listSync()
        .where((f) => p.basename(f.path).startsWith('seg_'))
        .where((f) => f.path.endsWith('.mp4') && !f.path.contains('partial'))
        .length;
    expect(kept, greaterThan(0));
    final first = <double>[];
    final job = await renders.render(id, onProgress: first.add);
    expect(job.status, 'done');
    // Le premier avancement signalé inclut déjà les scènes reprises.
    expect(first.first, greaterThan(0.2));
  });

  test('erreurs explicites et consignées', () async {
    final empty = await project([]);
    await expectLater(
      renders.render(empty),
      throwsA(isA<RenderException>().having((e) => e.key, 'k', 'errNoScenes')),
    );
    final art = await media.addIllustration(Illustration.boss, 'x');
    final id = await project([scene(500, visual: art.id)]);
    File(art.path).deleteSync();
    await expectLater(
      renders.render(id),
      throwsA(
        isA<RenderException>().having((e) => e.key, 'k', 'errMediaMissing'),
      ),
    );
    expect(renders.busy, isFalse);
    final jobs = await db.watchJobs().first;
    expect(jobs.map((j) => j.status), everyElement('failed'));
  });

  test('1080x1920 à 60 images par seconde', () async {
    final id = await project([
      scene(500, caption: 'HD'),
    ], const MontageSettings(format: VideoFormat.vertical1080, fps: 60));
    final job = await renders.render(id);
    final r = await Process.run('ffprobe', [
      '-v', 'error', '-select_streams', 'v', '-show_entries', //
      'stream=width,height,r_frame_rate', '-of', 'csv=p=0', job.outputPath!,
    ]);
    expect((r.stdout as String).trim(), '1080,1920,60/1');
  });
}
