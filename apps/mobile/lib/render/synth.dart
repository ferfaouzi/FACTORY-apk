import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/scene_models.dart';

const _rate = 44100;

/// Musiques et bruitages originaux, calculés par l'application : aucun
/// enregistrement tiers n'est utilisé.
Uint8List synthMusic(MusicBed bed) {
  // Notes MIDI par temps ; -1 = silence.
  final (bpm, bass, melody, soft) = switch (bed) {
    MusicBed.comic => (
      132,
      [48, 55, 48, 55, 53, 60, 53, 55],
      [72, -1, 76, 74, -1, 72, 79, -1, 77, -1, 76, 72, 74, -1, 71, -1],
      false,
    ),
    MusicBed.motivation => (
      112,
      [45, 45, 41, 41, 48, 48, 43, 43],
      [69, 72, 76, 72, 69, 72, 77, 72, 67, 72, 76, 72, 67, 71, 74, 71],
      false,
    ),
    _ => (
      76,
      [50, 50, 46, 46, 41, 41, 45, 45],
      [65, -1, 69, -1, 74, -1, 72, -1, 69, -1, 65, -1, 64, -1, 61, -1],
      true,
    ),
  };
  final beat = _rate * 60 ~/ bpm;
  final out = Float64List(beat * bass.length);
  void note(int midi, int start, int length, double gain, double decay) {
    if (midi < 0) return;
    final f = 440 * math.pow(2, (midi - 69) / 12);
    for (var i = 0; i < length && start + i < out.length; i++) {
      final t = i / _rate;
      final attack = math.min(1, i / (soft ? 2200 : 200));
      final release = math.min(1, (length - i) / 900);
      final wave =
          math.sin(2 * math.pi * f * t) +
          0.35 * math.sin(4 * math.pi * f * t) +
          0.12 * math.sin(6 * math.pi * f * t);
      out[start + i] += wave * gain * attack * release * math.exp(-t * decay);
    }
  }

  for (final (i, n) in bass.indexed) {
    note(n, i * beat, beat, 0.30, 2.5);
    if (!soft) _tick(out, i * beat + beat ~/ 2);
  }
  for (final (i, n) in melody.indexed) {
    note(n, i * beat ~/ 2, soft ? beat : beat ~/ 2, 0.20, soft ? 2 : 5);
  }
  return _wav(out);
}

void _tick(Float64List out, int start) {
  final random = math.Random(start);
  for (var i = 0; i < 1800 && start + i < out.length; i++) {
    out[start + i] += (random.nextDouble() * 2 - 1) * 0.07 * math.exp(-i / 350);
  }
}

const soundEffects = ['whoosh', 'pop', 'buzzer', 'alarm'];

Uint8List synthEffect(String name) {
  final random = math.Random(5);
  final seconds = switch (name) {
    'pop' => 0.15,
    'alarm' => 1.2,
    _ => 0.6,
  };
  final out = Float64List((_rate * seconds).round());
  var low = 0.0;
  for (var i = 0; i < out.length; i++) {
    final t = i / _rate, p = i / out.length;
    out[i] = switch (name) {
      'whoosh' => () {
        low += (random.nextDouble() * 2 - 1 - low) * (0.02 + 0.25 * p);
        return low * math.sin(math.pi * p) * 0.9;
      }(),
      'pop' =>
        math.sin(2 * math.pi * (900 - 3500 * t) * t) * math.exp(-t * 28) * 0.8,
      'buzzer' =>
        (math.sin(2 * math.pi * 110 * t) >= 0 ? 0.28 : -0.28) *
            math.min(1, (1 - p) * 8),
      _ =>
        math.sin(2 * math.pi * ((t * 5).floor().isEven ? 880 : 660) * t) *
            0.35 *
            math.min(1, (1 - p) * 10),
    };
  }
  return _wav(out);
}

Uint8List _wav(Float64List samples) {
  final data = ByteData(44 + samples.length * 2);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, _rate, Endian.little)
    ..setUint32(28, _rate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (final (i, v) in samples.indexed) {
    data.setInt16(
      44 + i * 2,
      (v.clamp(-1.0, 1.0) * 32000).round(),
      Endian.little,
    );
  }
  return data.buffer.asUint8List();
}
