import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:path/path.dart' as p;

import '../render/caption_painter.dart';
import '../render/illustrations.dart';
import 'database.dart';

class MediaException implements Exception {
  const MediaException(this.key, [this.detail = '']);
  final String key;
  final String detail;
  @override
  String toString() => detail.isEmpty ? key : '$key : $detail';
}

const maxMediaBytes = 500 * 1024 * 1024;

/// Reconnaît le format d'après les premiers octets : l'extension peut mentir.
({String kind, String mime, String ext})? sniffMedia(Uint8List h) {
  bool at(int offset, List<int> bytes) =>
      h.length >= offset + bytes.length &&
      Iterable<int>.generate(bytes.length)
          .every((i) => h[offset + i] == bytes[i]);
  bool text(int offset, String s) => at(offset, s.codeUnits);

  if (at(0, [0x89, 0x50, 0x4E, 0x47])) {
    return (kind: 'image', mime: 'image/png', ext: 'png');
  }
  if (at(0, [0xFF, 0xD8, 0xFF])) {
    return (kind: 'image', mime: 'image/jpeg', ext: 'jpg');
  }
  if (text(0, 'RIFF') && text(8, 'WEBP')) {
    return (kind: 'image', mime: 'image/webp', ext: 'webp');
  }
  if (text(0, 'RIFF') && text(8, 'WAVE')) {
    return (kind: 'audio', mime: 'audio/wav', ext: 'wav');
  }
  if (text(4, 'ftyp')) {
    if (text(8, 'M4A') || text(8, 'M4B')) {
      return (kind: 'audio', mime: 'audio/mp4', ext: 'm4a');
    }
    if (text(8, 'hei') || text(8, 'mif1') || text(8, 'avif')) {
      return (kind: 'image', mime: 'image/heic', ext: 'heic');
    }
    return (kind: 'video', mime: 'video/mp4', ext: 'mp4');
  }
  if (at(0, [0x1A, 0x45, 0xDF, 0xA3])) {
    return (kind: 'video', mime: 'video/webm', ext: 'webm');
  }
  if (text(0, 'OggS')) return (kind: 'audio', mime: 'audio/ogg', ext: 'ogg');
  if (text(0, 'fLaC')) return (kind: 'audio', mime: 'audio/flac', ext: 'flac');
  if (at(0, [0xFF, 0xF1]) || at(0, [0xFF, 0xF9])) {
    return (kind: 'audio', mime: 'audio/aac', ext: 'aac');
  }
  if (text(0, 'ID3') || (h.length > 1 && h[0] == 0xFF && h[1] & 0xE0 == 0xE0)) {
    return (kind: 'audio', mime: 'audio/mpeg', ext: 'mp3');
  }
  return null;
}

class MediaService {
  MediaService(this.db, this.directory);
  final AppDatabase db;
  final Directory directory;

  Future<File> newFile(String ext) async {
    await directory.create(recursive: true);
    return File(p.join(directory.path, '${newId()}.$ext'));
  }

  /// Copie un fichier choisi par l'utilisateur dans le dossier privé.
  Future<MediaAsset> import(
    String sourcePath, {
    String? name,
    String source = 'import',
    String license = '',
  }) async {
    final file = File(sourcePath);
    final bytes = await file.length();
    if (bytes == 0) throw const MediaException('errFileEmpty');
    if (bytes > maxMediaBytes) throw const MediaException('errFileTooBig');
    final header = BytesBuilder();
    await file.openRead(0, 32).forEach(header.add);
    final type = sniffMedia(header.takeBytes());
    if (type == null) throw const MediaException('errFileType');

    final File target;
    if (type.kind == 'image') {
      // Redessiner l'image applique son orientation et retire ses métadonnées
      // (dont la position GPS éventuelle).
      target = await newFile('png');
      await target.writeAsBytes(await _normalizeImage(file));
    } else {
      target = await newFile(type.ext);
      await file.copy(target.path);
    }
    return _register(
      target,
      kind: type.kind,
      mime: type.kind == 'image' ? 'image/png' : type.mime,
      name: name ?? p.basename(sourcePath),
      source: source,
      license: license,
    );
  }

  Future<Uint8List> _normalizeImage(File file) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await file.readAsBytes(),
      );
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          final scale = 2400 / (w > h ? w : h);
          return scale >= 1
              ? ui.TargetImageSize(width: w, height: h)
              : ui.TargetImageSize(
                  width: (w * scale).round(),
                  height: (h * scale).round(),
                );
        },
      );
      final image = (await codec.getNextFrame()).image;
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      codec.dispose();
      return data!.buffer.asUint8List();
    } on Exception catch (e) {
      throw MediaException('errImageDecode', '$e');
    }
  }

  Future<MediaAsset> addIllustration(Illustration kind, String name) async {
    final file = await newFile('png');
    await file.writeAsBytes(
      await paintToPng(illustrationSize, (c) => paintIllustration(c, kind)),
    );
    return _register(
      file,
      kind: 'image',
      mime: 'image/png',
      name: name,
      source: 'illustration',
      license: 'Illustration originale Viral Factory',
    );
  }

  Future<MediaAsset> _register(
    File file, {
    required String kind,
    required String mime,
    required String name,
    required String source,
    required String license,
  }) async => db
      .into(db.mediaAssets)
      .insertReturning(
        MediaAssetsCompanion.insert(
          kind: kind,
          path: file.path,
          name: name,
          mime: mime,
          bytes: await file.length(),
          source: source,
          license: Value(license),
        ),
      );

  Future<void> remove(MediaAsset asset) async {
    await (db.delete(db.mediaAssets)..where((m) => m.id.equals(asset.id))).go();
    final file = File(asset.path);
    if (file.existsSync()) await file.delete();
  }
}
