import '../data/database.dart';

String _stamp(int ms, String separator) {
  String two(int v) => v.toString().padLeft(2, '0');
  final h = ms ~/ 3600000, m = ms ~/ 60000 % 60, s = ms ~/ 1000 % 60;
  return '${two(h)}:${two(m)}:${two(s)}$separator'
      '${(ms % 1000).toString().padLeft(3, '0')}';
}

Iterable<(int, int, String)> _cues(List<Scene> scenes) sync* {
  var start = 0;
  for (final s in scenes) {
    final text = [
      s.caption.trim(),
      s.caption2.trim(),
    ].where((t) => t.isNotEmpty).join('\n');
    if (text.isNotEmpty) yield (start, start + s.durationMs, text);
    start += s.durationMs;
  }
}

String toSrt(List<Scene> scenes) => _cues(scenes).indexed
    .map(
      (e) =>
          '${e.$1 + 1}\n${_stamp(e.$2.$1, ',')} --> ${_stamp(e.$2.$2, ',')}\n${e.$2.$3}\n',
    )
    .join('\n');

String toVtt(List<Scene> scenes) =>
    'WEBVTT\n\n${_cues(scenes).map((c) => '${_stamp(c.$1, '.')} --> ${_stamp(c.$2, '.')}\n${c.$3}\n').join('\n')}';
