import 'dart:async';
import 'dart:io';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:record/record.dart';

import '../data/database.dart';
import '../data/media_service.dart';
import 'content_provider.dart';

/// Voix de synthèse du téléphone (hors ligne si la voix est installée) et
/// enregistrement au micro.
class VoiceService {
  VoiceService(this.media);
  final MediaService media;
  final _tts = FlutterTts();
  final _recorder = AudioRecorder();

  /// Android n'a en général pas de voix tunisienne : l'arabe standard la
  /// remplace, et l'interface le signale.
  static const candidates = {
    'tn': ['ar-TN', 'ar', 'ar-SA', 'ar-EG', 'ar-001'],
    'ar': ['ar', 'ar-SA', 'ar-EG', 'ar-001'],
    'fr': ['fr-FR', 'fr'],
    'en': ['en-US', 'en-GB', 'en'],
  };

  Future<String?> availableLocale(String language) async {
    for (final c in candidates[language] ?? const ['fr-FR']) {
      final ok = await _tts
          .isLanguageAvailable(c)
          .timeout(const Duration(seconds: 10), onTimeout: () => false);
      if (ok == true) return c;
    }
    return null;
  }

  Future<MediaAsset> synthesize(
    String text, {
    required String language,
    double rate = 0.5,
    double pitch = 1,
  }) async {
    final locale = await availableLocale(language);
    if (locale == null) throw const ProviderException('errNoVoice');
    await _tts.setLanguage(locale);
    await _tts.setSpeechRate(rate);
    await _tts.setPitch(pitch);
    await _tts.awaitSynthCompletion(true);
    final temp = File('${Directory.systemTemp.path}/${newId()}.wav');
    try {
      await _tts
          .synthesizeToFile(text, temp.path, true)
          .timeout(const Duration(seconds: 60));
      if (!temp.existsSync() || await temp.length() < 100) {
        throw const ProviderException('errVoiceFailed');
      }
      return await media.import(
        temp.path,
        name: text.length > 40 ? '${text.substring(0, 40)}…' : text,
        source: 'tts',
        license: 'Voix de synthèse du téléphone ($locale)',
      );
    } on TimeoutException {
      throw const ProviderException('errVoiceFailed');
    } finally {
      if (temp.existsSync()) await temp.delete();
    }
  }

  String? _recordingPath;

  Future<void> startRecording() async {
    if (!await _recorder.hasPermission()) {
      throw const ProviderException('errMicPermission');
    }
    final path = '${Directory.systemTemp.path}/${newId()}.wav';
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        numChannels: 1,
        noiseSuppress: true,
      ),
      path: path,
    );
    _recordingPath = path;
  }

  Future<MediaAsset> stopRecording(String name) async {
    final path = await _recorder.stop() ?? _recordingPath;
    _recordingPath = null;
    if (path == null) throw const ProviderException('errVoiceFailed');
    try {
      return await media.import(path, name: name, source: 'recording');
    } finally {
      final file = File(path);
      if (file.existsSync()) await file.delete();
    }
  }

  Future<void> cancelRecording() async {
    _recordingPath = null;
    await _recorder.cancel();
  }
}
