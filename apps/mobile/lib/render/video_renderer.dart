import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../data/database.dart';
import '../domain/scene_models.dart';
import 'caption_painter.dart';
import 'ffmpeg_runner.dart';
import 'synth.dart';

class RenderException implements Exception {
  const RenderException(this.key, [this.detail = '']);

  /// Clé de traduction.
  final String key;
  final String detail;
  @override
  String toString() => detail.isEmpty ? key : '$key\n$detail';
}

class RenderCancelled implements Exception {
  const RenderCancelled();
}

/// Assemble un projet en MP4 H.264/AAC.
///
/// Chaque scène est encodée dans son propre fichier, nommé d'après l'empreinte
/// de tout ce qui la compose. Un rendu interrompu reprend donc aux scènes
/// manquantes, et modifier une scène ne recalcule que ce qui en dépend.
class VideoRenderer {
  VideoRenderer(this.runner, this.workDir);

  final FfmpegRunner runner;
  final Directory workDir;
  bool _cancelled = false;

  static const transitionSeconds = 0.35;

  Future<void> cancel() async {
    _cancelled = true;
    await runner.cancel();
  }

  static Size outputSize(MontageSettings m, {required bool preview}) {
    if (!preview) {
      return Size(m.format.width.toDouble(), m.format.height.toDouble());
    }
    final scale = 360 / math.min(m.format.width, m.format.height);
    int even(int v) => (v * scale / 2).round() * 2;
    return Size(
      even(m.format.width).toDouble(),
      even(m.format.height).toDouble(),
    );
  }

  /// Renvoie le nombre de scènes reprises du cache.
  Future<int> render({
    required List<Scene> scenes,
    required Map<String, MediaAsset> media,
    required MontageSettings settings,
    required File output,
    bool preview = false,
    void Function(double progress)? onProgress,
  }) async {
    _cancelled = false;
    if (scenes.isEmpty) throw const RenderException('errNoScenes');
    await workDir.create(recursive: true);
    final size = outputSize(settings, preview: preview);
    final fps = preview ? math.min(settings.fps, 24) : settings.fps;
    final frames = [
      for (final s in scenes) math.max(1, (s.durationMs * fps / 1000).round()),
    ];
    final totalFrames = frames.reduce((a, b) => a + b);

    // Les scènes comptent pour 90 % du travail, l'assemblage pour 10 %.
    var doneFrames = 0;
    void report(double sceneFrames) => onProgress?.call(
      (0.9 * (doneFrames + sceneFrames) / totalFrames).clamp(0.0, 0.9),
    );

    final segments = <File>[];
    var cached = 0;
    var previousHash = '';
    for (final (i, scene) in scenes.indexed) {
      _checkCancelled();
      final asset = scene.visualId == null ? null : media[scene.visualId];
      if (asset != null && !File(asset.path).existsSync()) {
        throw RenderException('errMediaMissing', asset.name);
      }
      final edit = SceneEdit.parse(scene.editJson);
      final hasTransition = i > 0 && edit.transition != SceneTransition.cut;
      final hash = sha1
          .convert(
            utf8.encode(
              jsonEncode([
                'v1',
                asset?.path,
                asset?.bytes,
                scene.caption,
                scene.caption2,
                scene.durationMs,
                scene.editJson,
                [
                  settings.captionSize,
                  settings.captionPosition.name,
                  settings.captionColor,
                  settings.highlightColor,
                  settings.activeWord,
                  settings.captionBox,
                  settings.watermark,
                ],
                size.width,
                size.height,
                fps,
                preview,
                if (asset == null) i % 3,
                if (hasTransition) previousHash,
              ]),
            ),
          )
          .toString();
      previousHash = hash;
      final segment = File(p.join(workDir.path, 'seg_$hash.mp4'));
      if (segment.existsSync()) {
        cached++;
      } else {
        await _renderScene(
          index: i,
          scene: scene,
          edit: edit,
          asset: asset,
          settings: settings,
          size: size,
          fps: fps,
          frames: frames[i],
          preview: preview,
          previous: hasTransition ? segments.last : null,
          target: segment,
          onFrames: (f) => report(math.min(f, frames[i].toDouble())),
        );
      }
      segments.add(segment);
      doneFrames += frames[i];
      report(0);
    }

    await _assemble(
      segments: segments,
      scenes: scenes,
      media: media,
      settings: settings,
      starts: [
        for (var i = 0, at = 0; i < frames.length; at += frames[i++])
          at * 1000 ~/ fps,
      ],
      totalSeconds: totalFrames / fps,
      output: output,
      onProgress: (f) => onProgress?.call(0.9 + 0.1 * f.clamp(0.0, 1.0)),
    );
    onProgress?.call(1);

    final keep = segments.map((s) => s.path).toSet();
    await for (final f in workDir.list()) {
      if (f is File && !keep.contains(f.path)) await f.delete();
    }
    return cached;
  }

  void _checkCancelled() {
    if (_cancelled) throw const RenderCancelled();
  }

  Future<void> _run(
    List<String> args, {
    void Function(Duration)? onTime,
  }) async {
    _checkCancelled();
    final result = await runner.run(args, onTime: onTime, keepLog: false);
    _checkCancelled();
    if (!result.ok) {
      final log = result.log.trim();
      throw RenderException(
        'errFfmpeg',
        log.substring(math.max(0, log.length - 1200)),
      );
    }
  }

  Future<void> _renderScene({
    required int index,
    required Scene scene,
    required SceneEdit edit,
    required MediaAsset? asset,
    required MontageSettings settings,
    required Size size,
    required int fps,
    required int frames,
    required bool preview,
    required File? previous,
    required File target,
    required void Function(double frames) onFrames,
  }) async {
    final w = size.width.round(), h = size.height.round();
    final seconds = frames / fps;
    final base = p.withoutExtension(target.path);
    final captions = await _writeCaptions(scene, settings, size, seconds, base);

    final inputs = <String>[];
    final filters = <String>[];
    // Suréchantillonner avant le zoom évite les tremblements de zoompan.
    final over = edit.motion == Motion.none ? 1.0 : 1.5;
    int even(double v) => (v / 2).round() * 2;
    final ow = even(w * over), oh = even(h * over);
    final rotate = switch (edit.rotation % 4) {
      1 => 'transpose=1,',
      2 => 'hflip,vflip,',
      3 => 'transpose=2,',
      _ => '',
    };
    final frame =
        '${rotate}scale=${even(ow * edit.zoom)}:${even(oh * edit.zoom)}:'
        'force_original_aspect_ratio=increase,crop=$ow:$oh,setsar=1,'
        'eq=brightness=${edit.brightness.toStringAsFixed(3)}:'
        'contrast=${edit.contrast.toStringAsFixed(3)}:'
        'saturation=${edit.saturation.toStringAsFixed(3)}';

    if (asset == null) {
      const palettes = [
        ('0x6A3DF0', '0x160B3A'),
        ('0x123B6D', '0x050B1C'),
        ('0x7A1F5C', '0x1B0A16'),
      ];
      final (c0, c1) = palettes[index % 3];
      inputs.addAll([
        '-f', 'lavfi', '-i', //
        'gradients=s=${w}x$h:c0=$c0:c1=$c1:x0=0:y0=0:x1=$w:y1=$h:'
            'nb_colors=2:speed=0.01:r=$fps',
      ]);
      filters.add('[0:v]setsar=1,format=yuv420p[bg]');
    } else {
      final still = asset.kind == 'image';
      if (!still && edit.trimStartMs > 0) {
        inputs.addAll(['-ss', '${edit.trimStartMs / 1000}']);
      }
      inputs.addAll(['-i', asset.path]);
      const z = 0.14;
      final progress = 'min(on/$frames,1)';
      final motion = switch (edit.motion) {
        Motion.none => '',
        Motion.zoomIn => "z='1+$z*$progress':x='iw/2-iw/zoom/2'",
        Motion.zoomOut => "z='${1 + z}-$z*$progress':x='iw/2-iw/zoom/2'",
        Motion.panLeft => "z='${1 + z}':x='(iw-iw/zoom)*(1-$progress)'",
        Motion.panRight => "z='${1 + z}':x='(iw-iw/zoom)*$progress'",
      };
      final animate = motion.isEmpty
          ? ''
          : ",zoompan=$motion:y='ih/2-ih/zoom/2':d=1:s=${w}x$h:fps=$fps";
      // Une image est décodée une seule fois, puis répétée en mémoire.
      final timing = still
          ? 'loop=loop=-1:size=1:start=0,setpts=N/($fps*TB),fps=$fps'
          : 'setpts=PTS-STARTPTS,fps=$fps,tpad=stop_mode=clone:stop_duration=${seconds.ceil()}';
      filters.add(
        still
            ? '[0:v]$frame,format=yuv420p,$timing$animate,setsar=1,format=yuv420p[bg]'
            : '[0:v]$timing,$frame$animate,setsar=1,format=yuv420p[bg]',
      );
    }

    var last = 'bg';
    var input = 1;
    if (captions != null) {
      inputs.addAll(['-f', 'concat', '-safe', '0', '-i', captions.path]);
      filters
        ..add(
          // Cadence fixe d'abord : sinon le fondu ne voit qu'une image par mot.
          '[$input:v]fps=$fps,format=rgba,fade=t=in:st=0:d=0.2:alpha=1,'
          'setpts=PTS-STARTPTS[cap]',
        )
        ..add('[$last][cap]overlay=0:0:eof_action=repeat,format=yuv420p[txt]');
      last = 'txt';
      input++;
    }
    File? lastFrame;
    if (previous != null) {
      lastFrame = File('$base.prev.png');
      await _run([
        '-sseof', '-0.5', '-i', previous.path, //
        '-update', '1', '-pix_fmt', 'rgb24', lastFrame.path,
      ]);
      final name = switch (edit.transition) {
        SceneTransition.slideLeft => 'slideleft',
        SceneTransition.wipeUp => 'wipeup',
        SceneTransition.circle => 'circleopen',
        _ => 'fade',
      };
      final d = math.min(transitionSeconds, seconds / 2);
      inputs.addAll(['-i', lastFrame.path]);
      filters
        ..add(
          '[$input:v]scale=$w:$h,setsar=1,format=yuv420p,'
          'loop=loop=${(d * fps).ceil() + 2}:size=1:start=0,'
          'setpts=N/($fps*TB),fps=$fps,settb=AVTB[prev]',
        )
        ..add('[$last]fps=$fps,settb=AVTB[cur]')
        ..add(
          '[prev][cur]xfade=transition=$name:duration=$d:offset=0,'
          'format=yuv420p[mix]',
        );
      last = 'mix';
    }

    // Écrire à côté puis renommer : un segment présent est toujours complet.
    final partial = File('$base.partial.mp4');
    await _run([
      ...inputs,
      '-filter_complex', filters.join(';'), //
      '-map', '[$last]', '-an',
      '-frames:v', '$frames', '-r', '$fps',
      '-c:v', 'libx264', '-preset', preview ? 'ultrafast' : 'veryfast',
      '-crf', preview ? '30' : '20',
      '-pix_fmt', 'yuv420p', '-profile:v', 'high',
      '-g', '${fps * 2}', '-video_track_timescale', '90000',
      partial.path,
    ], onTime: (t) => onFrames(t.inMilliseconds * fps / 1000));
    await partial.rename(target.path);

    for (final f in [?captions, ?lastFrame]) {
      if (f.existsSync()) await f.delete();
    }
  }

  /// Une image par mot actif, enchaînées par le démultiplexeur « concat ».
  Future<File?> _writeCaptions(
    Scene scene,
    MontageSettings settings,
    Size size,
    double seconds,
    String base,
  ) async {
    final painter = CaptionPainter(settings);
    final text = scene.caption.trim(), text2 = scene.caption2.trim();
    if (text.isEmpty && text2.isEmpty && settings.watermark.trim().isEmpty) {
      return null;
    }
    final words = painter.words(text);
    final animated = settings.activeWord && words.length > 1;
    final steps = animated ? words.length : 1;
    final weights = [
      for (var i = 0; i < steps; i++) animated ? words[i].length + 2 : 1,
    ];
    final total = weights.reduce((a, b) => a + b);
    // Le dernier mot est atteint un peu avant la fin de la scène.
    final speaking = seconds * 0.9;
    final list = StringBuffer('ffconcat version 1.0\n');
    late String name;
    for (var i = 0; i < steps; i++) {
      _checkCancelled();
      name = '${p.basename(base)}.cap$i.png';
      await File(p.join(workDir.path, name)).writeAsBytes(
        await painter.png(
          size,
          text: text,
          text2: text2,
          activeWord: animated ? i : null,
        ),
      );
      final duration =
          speaking * weights[i] / total +
          (i == steps - 1 ? seconds - speaking : 0);
      list.write("file '$name'\nduration ${duration.toStringAsFixed(3)}\n");
    }
    list.write("file '$name'\n");
    final file = File('$base.txt');
    await file.writeAsString(list.toString());
    return file;
  }

  Future<void> _assemble({
    required List<File> segments,
    required List<Scene> scenes,
    required Map<String, MediaAsset> media,
    required MontageSettings settings,
    required List<int> starts,
    required double totalSeconds,
    required File output,
    required void Function(double) onProgress,
  }) async {
    final list = File(p.join(workDir.path, 'segments.txt'));
    await list.writeAsString(
      segments.map((s) => "file '${p.basename(s.path)}'").join('\n'),
    );
    final inputs = ['-f', 'concat', '-safe', '0', '-i', list.path];
    final filters = <String>[];
    final voices = <String>[], effects = <String>[];
    var n = 1;
    const format =
        'aresample=44100,aformat=sample_fmts=fltp:channel_layouts=stereo';

    for (final (i, scene) in scenes.indexed) {
      final edit = SceneEdit.parse(scene.editJson);
      final seconds = scene.durationMs / 1000;
      final fadeAt = math.max(0, seconds - 0.08).toStringAsFixed(3);

      void place(String label, double volume, List<String> bus) {
        filters.add(
          '[$n:a]$format,atrim=0:$seconds,asetpts=PTS-STARTPTS,'
          'afade=t=out:st=$fadeAt:d=0.08,volume=$volume,'
          'adelay=${starts[i]}:all=1[$label]',
        );
        bus.add('[$label]');
        n++;
      }

      final voice = scene.voiceId == null ? null : media[scene.voiceId];
      if (voice != null) {
        if (!File(voice.path).existsSync()) {
          throw RenderException('errMediaMissing', voice.name);
        }
        inputs.addAll(['-i', voice.path]);
        place('v$i', edit.voiceVolume, voices);
      }
      final visual = scene.visualId == null ? null : media[scene.visualId];
      if (edit.keepAudio && visual?.kind == 'video') {
        if (!await hasAudio(visual!.path)) {
          throw RenderException('errNoAudioTrack', visual.name);
        }
        inputs.addAll([
          '-ss', '${edit.trimStartMs / 1000}', '-i', visual.path, //
        ]);
        place('k$i', edit.voiceVolume, voices);
      }
      final sfx = SceneDirection.parse(scene.directionJson).sfx.trim();
      if (soundEffects.contains(sfx)) {
        final file = File(p.join(workDir.path, 'sfx_$sfx.wav'));
        await file.writeAsBytes(synthEffect(sfx));
        inputs.addAll(['-i', file.path]);
        place('e$i', 0.6, effects);
      }
    }

    String? musicPath;
    final imported = media[settings.musicAssetId];
    if (settings.musicAssetId != null) {
      if (imported == null || !File(imported.path).existsSync()) {
        throw const RenderException('errMusicMissing');
      }
      musicPath = imported.path;
    } else if (settings.music != MusicBed.none) {
      final file = File(p.join(workDir.path, 'music.wav'));
      await file.writeAsBytes(synthMusic(settings.music));
      musicPath = file.path;
    }

    final mix = <String>[];
    if (voices.isNotEmpty) {
      filters.add(
        '${voices.join()}amix=inputs=${voices.length}:normalize=0:'
        'duration=longest,apad,atrim=0:$totalSeconds[voice]',
      );
    }
    if (musicPath != null) {
      inputs.addAll(['-stream_loop', '-1', '-i', musicPath]);
      final fadeOut = math.max(0, totalSeconds - 1.2).toStringAsFixed(3);
      final music =
          '[$n:a]$format,atrim=0:$totalSeconds,asetpts=PTS-STARTPTS,'
          'volume=${settings.musicVolume},afade=t=in:d=0.4,'
          'afade=t=out:st=$fadeOut:d=1.2';
      n++;
      if (voices.isEmpty) {
        filters.add('$music[music]');
      } else {
        // La musique baisse d'elle-même quand la voix parle.
        filters
          ..add('$music[rawmusic]')
          ..add('[voice]asplit[voicemix][key]')
          ..add(
            '[rawmusic][key]sidechaincompress=threshold=0.03:ratio=6:'
            'attack=20:release=300[music]',
          );
      }
      mix.add('[music]');
    }
    if (voices.isNotEmpty) {
      mix.add(musicPath == null ? '[voice]' : '[voicemix]');
    }
    mix.addAll(effects);

    if (mix.isEmpty) {
      inputs.addAll([
        '-f', 'lavfi', '-i', 'anullsrc=r=44100:cl=stereo', //
      ]);
      filters.add('[$n:a]atrim=0:$totalSeconds[a]');
    } else {
      filters.add(
        '${mix.join()}amix=inputs=${mix.length}:normalize=0:duration=longest,'
        'apad,atrim=0:$totalSeconds,loudnorm=I=-14:TP=-1.5:LRA=11,'
        'aresample=44100[a]',
      );
    }

    await output.parent.create(recursive: true);
    final partial = File('${p.withoutExtension(output.path)}.partial.mp4');
    try {
      await _run([
        ...inputs,
        '-filter_complex', filters.join(';'), //
        '-map', '0:v', '-map', '[a]',
        '-c:v', 'copy', '-c:a', 'aac', '-b:a', '160k', '-ar', '44100',
        '-t', '$totalSeconds', '-movflags', '+faststart',
        partial.path,
      ], onTime: (t) => onProgress(t.inMilliseconds / 1000 / totalSeconds));
      await partial.rename(output.path);
    } finally {
      if (partial.existsSync()) await partial.delete();
    }
  }

  Future<bool> hasAudio(String path) async => (await runner.run([
    '-i',
    path,
    '-map',
    '0:a:0',
    '-t',
    '0.1',
    '-f',
    'null',
    '-',
  ])).ok;
}

/// Mesures faites sur un fichier audio ou vidéo réel.
class AudioMeasure {
  const AudioMeasure({this.meanDb, this.maxDb, this.silences = const []});
  final double? meanDb;
  final double? maxDb;

  /// Durées, en secondes, des silences de plus d'une seconde et demie.
  final List<double> silences;
}

Future<AudioMeasure> measureAudio(FfmpegRunner runner, String path) async {
  final result = await runner.run([
    '-i', path, '-map', '0:a:0', '-af', //
    'silencedetect=noise=-45dB:d=1.5,volumedetect', '-f', 'null', '-',
  ]);
  if (!result.ok) throw const RenderException('errMeasure');
  double? read(String name) => double.tryParse(
    RegExp('$name: (-?[\\d.]+) dB').firstMatch(result.log)?.group(1) ?? '',
  );
  return AudioMeasure(
    meanDb: read('mean_volume'),
    maxDb: read('max_volume'),
    silences: [
      for (final m in RegExp(
        r'silence_duration: ([\d.]+)',
      ).allMatches(result.log))
        double.parse(m.group(1)!),
    ],
  );
}

/// Durée annoncée par FFmpeg, ou null si le fichier n'est pas lisible.
Future<Duration?> mediaDuration(FfmpegRunner runner, String path) async {
  final result = await runner.run(['-i', path, '-t', '0', '-f', 'null', '-']);
  final m = RegExp(r'Duration: (\d+):(\d+):(\d+)\.(\d+)')
      .firstMatch(result.log);
  if (m == null) return null;
  return Duration(
    hours: int.parse(m.group(1)!),
    minutes: int.parse(m.group(2)!),
    seconds: int.parse(m.group(3)!),
    milliseconds: int.parse(m.group(4)!) * 10,
  );
}
