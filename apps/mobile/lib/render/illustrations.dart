import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Illustrations originales dessinées par le code de l'application. Elles
/// évitent toute question de droits et fonctionnent hors ligne.
enum Illustration {
  machineStopped,
  electricCabinet,
  boss,
  technicianStare,
  clock,
  backdropViolet,
  backdropSunset,
  backdropNight,
}

const illustrationSize = Size(1080, 1920);

const _skin = Color(0xFFE0A070);
const _skinDark = Color(0xFFC98557);
const _ink = Color(0xFF1B1F2E);

void paintIllustration(Canvas c, Illustration kind) {
  switch (kind) {
    case Illustration.machineStopped:
      _workshop(c);
      _machine(c);
    case Illustration.electricCabinet:
      _workshop(c);
      _cabinet(c);
      _person(c, const Offset(300, 960), 1.05, boss: false, back: true);
    case Illustration.boss:
      _office(c);
      _person(c, const Offset(540, 760), 1.75, boss: true);
    case Illustration.technicianStare:
      _workshop(c);
      _person(c, const Offset(540, 760), 2.05, boss: false, stare: true);
    case Illustration.clock:
      _backdrop(c, const Color(0xFF7A1022), const Color(0xFF1B0A16));
      _clock(c);
    case Illustration.backdropViolet:
      _backdrop(c, const Color(0xFF6A3DF0), const Color(0xFF160B3A));
      _bubbles(c, 3);
    case Illustration.backdropSunset:
      _backdrop(c, const Color(0xFFFF8A4C), const Color(0xFF7A1F5C));
      _bubbles(c, 7);
    case Illustration.backdropNight:
      _backdrop(c, const Color(0xFF123B6D), const Color(0xFF050B1C));
      _bubbles(c, 11);
  }
}

Paint _fill(Color color) => Paint()..color = color;

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round
  ..strokeWidth = width;

RRect _rr(double l, double t, double w, double h, double r) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

void _backdrop(Canvas c, Color top, Color bottom) {
  final rect = Offset.zero & illustrationSize;
  c.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(rect),
  );
}

void _bubbles(Canvas c, int seed) {
  final random = math.Random(seed);
  for (var i = 0; i < 16; i++) {
    c.drawCircle(
      Offset(random.nextDouble() * 1080, random.nextDouble() * 1920),
      40 + random.nextDouble() * 190,
      _fill(Color.fromRGBO(255, 255, 255, 0.03 + random.nextDouble() * 0.05)),
    );
  }
}

void _workshop(Canvas c) {
  _backdrop(c, const Color(0xFF3C5A78), const Color(0xFF22344A));
  for (var i = 0; i < 4; i++) {
    c.drawRRect(
      _rr(60 + i * 260, 130, 190, 210, 12),
      _fill(const Color(0xFF9CC7E0)),
    );
    c.drawLine(
      Offset(155 + i * 260, 130),
      Offset(155 + i * 260, 340),
      _line(const Color(0xFF3C5A78), 10),
    );
  }
  c.drawRect(
    const Rect.fromLTWH(0, 1250, 1080, 670),
    _fill(const Color(0xFF55606C)),
  );
  for (var x = -200.0; x < 1200; x += 160) {
    c.drawPath(
      Path()
        ..moveTo(x, 1250)
        ..lineTo(x + 80, 1250)
        ..lineTo(x + 40, 1300)
        ..lineTo(x - 40, 1300)
        ..close(),
      _fill(const Color(0xFFF2C230)),
    );
  }
}

void _office(Canvas c) {
  _backdrop(c, const Color(0xFFE9D8B8), const Color(0xFFB8925E));
  c.drawRRect(_rr(90, 170, 330, 380, 16), _fill(const Color(0xFF8FC6E8)));
  c.drawRRect(_rr(90, 170, 330, 380, 16), _line(const Color(0xFF6B4A2A), 18));
  c.drawRRect(_rr(690, 200, 300, 220, 10), _fill(const Color(0xFFFDFBF4)));
  final chart = Path()
    ..moveTo(720, 380)
    ..lineTo(790, 330)
    ..lineTo(850, 350)
    ..lineTo(950, 240);
  c.drawPath(chart, _line(const Color(0xFF2E9E5B), 12));
  c.drawRect(
    const Rect.fromLTWH(0, 1380, 1080, 540),
    _fill(const Color(0xFF6B4A2A)),
  );
  c.drawRect(
    const Rect.fromLTWH(0, 1380, 1080, 30),
    _fill(const Color(0xFF8A6238)),
  );
}

void _machine(Canvas c) {
  c.drawOval(
    const Rect.fromLTWH(110, 1180, 860, 120),
    _fill(const Color(0x55000000)),
  );
  c.drawRRect(_rr(140, 640, 800, 590, 36), _fill(const Color(0xFF2F9E8F)));
  c.drawRRect(_rr(140, 640, 800, 110, 36), _fill(const Color(0xFF3FBDAC)));
  c.drawRRect(_rr(200, 800, 400, 300, 22), _fill(const Color(0xFF17313A)));
  // Engrenages immobiles derrière la vitre.
  _gear(c, const Offset(320, 960), 90, const Color(0xFFB9C4CC));
  _gear(c, const Offset(470, 900), 62, const Color(0xFF8C9AA5));
  // Pupitre avec arrêt d'urgence.
  c.drawRRect(_rr(660, 800, 220, 300, 18), _fill(const Color(0xFFDDE3E8)));
  c.drawRRect(_rr(685, 825, 170, 90, 8), _fill(const Color(0xFF7A1022)));
  c.drawLine(
    const Offset(735, 850),
    const Offset(805, 890),
    _line(const Color(0xFFFFFFFF), 12),
  );
  c.drawLine(
    const Offset(805, 850),
    const Offset(735, 890),
    _line(const Color(0xFFFFFFFF), 12),
  );
  c.drawCircle(const Offset(770, 1010), 56, _fill(const Color(0xFFF2C230)));
  c.drawCircle(const Offset(770, 1010), 40, _fill(const Color(0xFFD7263D)));
  // Gyrophare rouge.
  c.drawRRect(_rr(500, 560, 80, 90, 8), _fill(const Color(0xFF55606C)));
  c.drawCircle(
    const Offset(540, 520),
    150,
    Paint()
      ..shader =
          const RadialGradient(colors: [Color(0xAAFF3B3B), Color(0x00FF3B3B)])
              .createShader(
                Rect.fromCircle(center: const Offset(540, 520), radius: 150),
              ),
  );
  c.drawRRect(_rr(500, 480, 80, 90, 36), _fill(const Color(0xFFFF3B3B)));
  // Fumée.
  for (final (x, y, r) in [
    (840.0, 590.0, 46.0),
    (890.0, 510.0, 62.0),
    (850.0, 410.0, 80.0),
  ]) {
    c.drawCircle(Offset(x, y), r, _fill(const Color(0x66E6EBEF)));
  }
  for (final x in [220.0, 800.0]) {
    c.drawRRect(_rr(x, 1220, 70, 50, 8), _fill(_ink));
  }
}

void _gear(Canvas c, Offset at, double r, Color color) {
  for (var i = 0; i < 8; i++) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(i * math.pi / 4);
    c.drawRRect(_rr(-r * .18, -r * 1.25, r * .36, r * .5, 6), _fill(color));
    c.restore();
  }
  c.drawCircle(at, r, _fill(color));
  c.drawCircle(at, r * .35, _fill(const Color(0xFF17313A)));
}

void _cabinet(Canvas c) {
  c.drawRRect(_rr(470, 400, 540, 880, 18), _fill(const Color(0xFFB9C4CC)));
  c.drawRRect(_rr(500, 430, 480, 820, 10), _fill(const Color(0xFF3A434D)));
  for (var row = 0; row < 4; row++) {
    for (var i = 0; i < 6; i++) {
      final left = 525.0 + i * 74, top = 465.0 + row * 200;
      c.drawRRect(
        _rr(left, top, 60, 92, 6),
        _fill(
          (i + row).isEven ? const Color(0xFFEDF1F4) : const Color(0xFF7FA7C4),
        ),
      );
      c.drawCircle(
        Offset(left + 30, top + 26),
        9,
        _fill(
          (i * 7 + row * 3) % 4 == 0
              ? const Color(0xFFD7263D)
              : const Color(0xFF2E9E5B),
        ),
      );
    }
  }
  // Fils emmêlés, tracé fixe d'une exécution à l'autre.
  const colors = [
    Color(0xFFD7263D),
    Color(0xFFF2C230),
    Color(0xFF2E9E5B),
    Color(0xFF3D7BE0),
    Color(0xFFFF8A4C),
  ];
  final random = math.Random(27);
  for (var i = 0; i < 26; i++) {
    double x() => 520 + random.nextDouble() * 440;
    double y() => 560 + random.nextDouble() * 640;
    c.drawPath(
      Path()
        ..moveTo(x(), y())
        ..cubicTo(x(), y(), x(), y(), x(), y()),
      _line(colors[i % colors.length], 8),
    );
  }
}

/// Personnage fictif. [at] est le centre de la tête, [s] l'échelle.
void _person(
  Canvas c,
  Offset at,
  double s, {
  required bool boss,
  bool back = false,
  bool stare = false,
}) {
  c.save();
  c.translate(at.dx, at.dy);
  c.scale(s);
  final suit = boss ? const Color(0xFF2B3A67) : const Color(0xFF2F6FB5);

  // Corps et bras.
  c.drawRRect(_rr(-120, 105, 240, 1300, 70), _fill(suit));
  if (boss) {
    c.drawPath(
      Path()
        ..moveTo(-45, 105)
        ..lineTo(45, 105)
        ..lineTo(0, 230)
        ..close(),
      _fill(const Color(0xFFFFFFFF)),
    );
    c.drawPath(
      Path()
        ..moveTo(-13, 120)
        ..lineTo(13, 120)
        ..lineTo(18, 205)
        ..lineTo(0, 232)
        ..lineTo(-18, 205)
        ..close(),
      _fill(const Color(0xFFD7263D)),
    );
    // Main levée, cinq doigts : « cinq minutes ».
    c.drawPath(
      Path()
        ..moveTo(100, 170)
        ..quadraticBezierTo(230, 190, 215, 40),
      _line(suit, 62),
    );
    final hand = _line(_skin, 19);
    for (var i = 0; i < 5; i++) {
      final angle = -math.pi / 2 + (i - 2) * 0.36;
      final reach = i == 0 || i == 4 ? 58.0 : 76.0;
      c.drawLine(
        const Offset(215, -8),
        Offset(215 + math.cos(angle) * reach, -8 + math.sin(angle) * reach),
        hand,
      );
    }
    c.drawCircle(const Offset(215, -2), 33, _fill(_skin));
    c.drawPath(
      Path()
        ..moveTo(-105, 175)
        ..quadraticBezierTo(-200, 270, -90, 330),
      _line(suit, 60),
    );
  } else {
    c.drawRect(
      const Rect.fromLTWH(-120, 235, 240, 22),
      _fill(const Color(0xFFF2C230)),
    );
    if (back) {
      // Il se gratte la tête devant l'armoire.
      c.drawPath(
        Path()
          ..moveTo(95, 160)
          ..quadraticBezierTo(215, 110, 100, 0),
        _line(suit, 52),
      );
      c.drawCircle(const Offset(88, -8), 28, _fill(_skin));
    } else {
      c.drawPath(
        Path()
          ..moveTo(-95, 180)
          ..quadraticBezierTo(-165, 330, 30, 330),
        _line(suit, 56),
      );
      c.drawPath(
        Path()
          ..moveTo(95, 180)
          ..quadraticBezierTo(165, 345, -40, 345),
        _line(suit, 56),
      );
    }
  }

  // Cou et tête.
  c.drawRRect(_rr(-34, 70, 68, 60, 20), _fill(_skinDark));
  if (!back) {
    c.drawCircle(const Offset(-92, 8), 20, _fill(_skinDark));
    c.drawCircle(const Offset(92, 8), 20, _fill(_skinDark));
  }
  c.drawOval(
    const Rect.fromLTWH(-90, -105, 180, 210),
    _fill(back ? const Color(0xFF2A1A12) : _skin),
  );

  if (boss) {
    c.drawPath(
      Path()
        ..moveTo(-92, -20)
        ..quadraticBezierTo(-95, -118, 0, -118)
        ..quadraticBezierTo(95, -118, 92, -20)
        ..quadraticBezierTo(60, -72, 0, -70)
        ..quadraticBezierTo(-60, -72, -92, -20)
        ..close(),
      _fill(const Color(0xFF2A1A12)),
    );
  } else {
    c.drawPath(
      Path()
        ..moveTo(-102, -40)
        ..quadraticBezierTo(-98, -145, 0, -145)
        ..quadraticBezierTo(98, -145, 102, -40)
        ..close(),
      _fill(const Color(0xFFF2C230)),
    );
    c.drawRRect(_rr(-118, -50, 236, 22, 11), _fill(const Color(0xFFD9A91C)));
    c.drawRRect(_rr(-14, -148, 28, 100, 12), _fill(const Color(0xFFD9A91C)));
  }
  if (back) {
    c.restore();
    return;
  }

  // Visage.
  for (final x in [-36.0, 36.0]) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, 0), width: 44, height: 34),
      _fill(const Color(0xFFFFFFFF)),
    );
    c.drawCircle(Offset(x, stare ? 1 : -2), 10, _fill(_ink));
    if (stare) {
      // Paupières mi-closes : le regard blasé vers la caméra.
      c.drawRect(
        Rect.fromCenter(center: Offset(x, -12), width: 50, height: 16),
        _fill(_skin),
      );
      c.drawLine(Offset(x - 22, -4), Offset(x + 22, -4), _line(_skinDark, 5));
    }
  }
  if (stare) {
    c.drawLine(const Offset(-60, -20), const Offset(-16, -20), _line(_ink, 8));
    c.drawLine(const Offset(18, -26), const Offset(60, -34), _line(_ink, 8));
    c.drawLine(const Offset(-30, 62), const Offset(30, 60), _line(_ink, 7));
    // Goutte de sueur.
    c.drawPath(
      Path()
        ..moveTo(72, -18)
        ..quadraticBezierTo(92, 14, 72, 20)
        ..quadraticBezierTo(54, 14, 72, -18),
      _fill(const Color(0xFF8FD3F4)),
    );
  } else {
    c.drawPath(
      Path()
        ..moveTo(-60, -28)
        ..quadraticBezierTo(-36, -44, -14, -30),
      _line(_ink, 8),
    );
    c.drawPath(
      Path()
        ..moveTo(14, -30)
        ..quadraticBezierTo(36, -44, 60, -28),
      _line(_ink, 8),
    );
    c.drawPath(
      Path()
        ..moveTo(-40, 48)
        ..quadraticBezierTo(0, 100, 40, 48)
        ..close(),
      _fill(const Color(0xFFFFFFFF)),
    );
    c.drawPath(
      Path()
        ..moveTo(-40, 48)
        ..quadraticBezierTo(0, 100, 40, 48)
        ..close(),
      _line(_ink, 6),
    );
  }
  c.drawPath(
    Path()
      ..moveTo(-34, 40)
      ..quadraticBezierTo(0, 22, 34, 40)
      ..quadraticBezierTo(0, 36, -34, 40),
    _fill(const Color(0xFF2A1A12)),
  );
  c.drawPath(
    Path()
      ..moveTo(0, 4)
      ..quadraticBezierTo(16, 26, -4, 28),
    _line(_skinDark, 7),
  );
  c.restore();
}

void _clock(Canvas c) {
  const at = Offset(540, 760);
  c.drawCircle(at + const Offset(0, 22), 372, _fill(const Color(0x55000000)));
  c.drawCircle(at, 360, _fill(const Color(0xFFF2C230)));
  c.drawCircle(at, 318, _fill(const Color(0xFFFFFBF0)));
  for (var i = 0; i < 12; i++) {
    final direction = Offset.fromDirection(i * math.pi / 6);
    c.drawLine(
      at + direction * 285,
      at + direction * (i % 3 == 0 ? 238 : 262),
      _line(_ink, i % 3 == 0 ? 16 : 9),
    );
  }
  // Aiguilles fondues : les cinq minutes s'étirent.
  c.drawPath(
    Path()
      ..moveTo(at.dx, at.dy)
      ..quadraticBezierTo(at.dx + 90, at.dy - 120, at.dx + 120, at.dy - 20),
    _line(_ink, 24),
  );
  c.drawPath(
    Path()
      ..moveTo(at.dx, at.dy)
      ..cubicTo(
        at.dx - 60,
        at.dy - 130,
        at.dx + 30,
        at.dy - 190,
        at.dx - 20,
        at.dy - 225,
      ),
    _line(_ink, 16),
  );
  c.drawCircle(at, 24, _fill(const Color(0xFFD7263D)));
  c.drawArc(
    Rect.fromCircle(center: at, radius: 210),
    -math.pi / 2,
    math.pi / 6,
    true,
    _fill(const Color(0x55D7263D)),
  );
}
