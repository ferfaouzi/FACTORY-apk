import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../domain/scene_models.dart';
import '../domain/text_tools.dart';

/// Zone où l'interface de TikTok ne recouvre pas le texte. Marges prudentes
/// choisies pour ce projet, TikTok pouvant changer son interface.
Rect safeArea(Size size) => size.height > size.width
    ? Rect.fromLTRB(
        size.width * 0.11,
        size.height * 0.10,
        size.width * 0.89,
        size.height * 0.78,
      )
    : Rect.fromLTRB(
        size.width * 0.06,
        size.height * 0.06,
        size.width * 0.94,
        size.height * 0.92,
      );

/// Dessine les sous-titres avec le moteur de texte de Flutter : les lettres
/// arabes sont liées et ordonnées correctement, sans dépendre de libass.
class CaptionPainter {
  const CaptionPainter(this.settings);
  final MontageSettings settings;

  static const font = 'Cairo';

  List<String> words(String text) =>
      text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  TextPainter _layout(
    String text,
    double fontSize,
    double maxWidth, {
    int? active,
    bool stroke = false,
  }) {
    final style = TextStyle(
      fontFamily: font,
      fontSize: fontSize,
      height: 1.35,
      fontWeight: FontWeight.w800,
      fontVariations: const [FontVariation('wght', 800)],
    );
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = fontSize * 0.18
      ..color = const Color(0xFF000000);
    TextStyle styled(bool highlighted) => stroke
        ? style.copyWith(foreground: outline)
        : style.copyWith(
            color: Color(
              highlighted ? settings.highlightColor : settings.captionColor,
            ),
          );
    final list = words(text);
    return TextPainter(
      text: TextSpan(
        style: styled(false),
        children: [
          for (final (i, w) in list.indexed) ...[
            TextSpan(text: w, style: styled(i == active)),
            if (i < list.length - 1) const TextSpan(text: ' '),
          ],
        ],
      ),
      textAlign: TextAlign.center,
      textDirection: isRtl(text) ? TextDirection.rtl : TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
  }

  /// Taille de police retenue : réduite tant que le texte dépasse sa zone.
  double fittedSize(String text, String text2, Size size) {
    final safe = safeArea(size);
    var fontSize =
        math.min(size.width, size.height) * 0.078 * settings.captionSize;
    final minimum = math.min(size.width, size.height) * 0.045;
    while (fontSize > minimum &&
        _blockHeight(text, text2, fontSize, safe.width) > safe.height * 0.5) {
      fontSize *= 0.92;
    }
    return fontSize;
  }

  double _blockHeight(String text, String text2, double fontSize, double w) =>
      (text.trim().isEmpty ? 0 : _layout(text, fontSize, w).height) +
      (text2.trim().isEmpty ? 0 : _layout(text2, fontSize * 0.7, w).height);

  /// Vrai si le texte déborde même à la taille minimale.
  bool overflows(String text, String text2, Size size) {
    final safe = safeArea(size);
    return _blockHeight(
          text,
          text2,
          fittedSize(text, text2, size),
          safe.width,
        ) >
        safe.height * 0.5;
  }

  void paint(
    Canvas canvas,
    Size size, {
    required String text,
    String text2 = '',
    int? activeWord,
  }) {
    final safe = safeArea(size);
    if (settings.watermark.trim().isNotEmpty) {
      final mark = TextPainter(
        text: TextSpan(
          text: settings.watermark.trim(),
          style: TextStyle(
            fontFamily: font,
            fontSize: size.shortestSide * 0.032,
            color: const Color(0xB3FFFFFF),
            shadows: const [Shadow(blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: safe.width);
      mark.paint(canvas, safe.topLeft);
    }
    if (text.trim().isEmpty && text2.trim().isEmpty) return;

    final fontSize = fittedSize(text, text2, size);
    final height = _blockHeight(text, text2, fontSize, safe.width);
    var y = switch (settings.captionPosition) {
      CaptionPosition.top => safe.top + size.height * 0.04,
      CaptionPosition.middle => safe.center.dy - height / 2,
      CaptionPosition.bottom => safe.bottom - height,
    };
    if (settings.captionBox) {
      final width = math.max(
        text.trim().isEmpty ? 0.0 : _layout(text, fontSize, safe.width).width,
        text2.trim().isEmpty
            ? 0.0
            : _layout(text2, fontSize * 0.7, safe.width).width,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(safe.center.dx, y + height / 2),
            width: width + fontSize,
            height: height + fontSize * 0.4,
          ),
          Radius.circular(fontSize * 0.35),
        ),
        Paint()..color = const Color(0xB3000000),
      );
    }

    void line(String value, double fs, int? active) {
      final stroke = _layout(value, fs, safe.width, stroke: true);
      final fill = _layout(value, fs, safe.width, active: active);
      final at = Offset(safe.center.dx - fill.width / 2, y);
      // Ombre portée : le contour, décalé et translucide.
      canvas.saveLayer(null, Paint()..color = const Color(0x66000000));
      stroke.paint(canvas, at + Offset(0, fs * 0.09));
      canvas.restore();
      stroke.paint(canvas, at);
      fill.paint(canvas, at);
      y += fill.height;
    }

    if (text.trim().isNotEmpty) line(text, fontSize, activeWord);
    if (text2.trim().isNotEmpty) line(text2, fontSize * 0.7, null);
  }

  Future<Uint8List> png(
    Size size, {
    required String text,
    String text2 = '',
    int? activeWord,
  }) => paintToPng(
    size,
    (canvas) =>
        paint(canvas, size, text: text, text2: text2, activeWord: activeWord),
  );
}

Future<Uint8List> paintToPng(Size size, void Function(Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  picture.dispose();
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}
