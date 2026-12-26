import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/return_code.dart';

class FfmpegResult {
  const FfmpegResult(this.ok, this.log);
  final bool ok;
  final String log;
}

/// Exécute FFmpeg. [onTime] reçoit la position réellement encodée. Avec
/// [keepLog] à faux, le journal n'est lu qu'en cas d'échec : sur Android, le
/// réclamer peut prendre plusieurs secondes.
abstract interface class FfmpegRunner {
  Future<FfmpegResult> run(
    List<String> args, {
    void Function(Duration time)? onTime,
    bool keepLog = true,
  });
  Future<void> cancel();
}

/// FFmpeg embarqué dans l'application (Android).
class KitRunner implements FfmpegRunner {
  FFmpegSession? _session;

  @override
  Future<FfmpegResult> run(
    List<String> args, {
    void Function(Duration time)? onTime,
    bool keepLog = true,
  }) async {
    final done = Completer<FfmpegResult>();
    _session = await FFmpegKit.executeWithArgumentsAsync(
      ['-hide_banner', '-y', ...args],
      (session) async {
        final code = await session.getReturnCode();
        final ok = ReturnCode.isSuccess(code);
        final log = ok && !keepLog ? null : await session.getAllLogsAsString();
        done.complete(FfmpegResult(ok, log ?? ''));
      },
      null,
      (s) => onTime?.call(Duration(milliseconds: s.getTime())),
    );
    final result = await done.future;
    _session = null;
    return result;
  }

  @override
  Future<void> cancel() async {
    final id = _session?.getSessionId();
    if (id != null) await FFmpegKit.cancel(id);
  }
}

/// FFmpeg installé sur la machine : tests et futures versions de bureau.
class ProcessRunner implements FfmpegRunner {
  Process? _process;

  @override
  Future<FfmpegResult> run(
    List<String> args, {
    void Function(Duration time)? onTime,
    bool keepLog = true,
  }) async {
    final process = _process = await Process.start('ffmpeg', [
      '-hide_banner',
      '-nostdin',
      '-y',
      '-progress',
      'pipe:1',
      ...args,
    ]);
    final log = StringBuffer();
    final errors = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .forEach(log.write);
    final progress = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .forEach((line) {
          final us = line.startsWith('out_time_us=')
              ? int.tryParse(line.substring(12))
              : null;
          if (us != null) onTime?.call(Duration(microseconds: us));
        });
    final code = await process.exitCode;
    await Future.wait([errors, progress]);
    _process = null;
    return FfmpegResult(code == 0, log.toString());
  }

  @override
  Future<void> cancel() async => _process?.kill();
}
