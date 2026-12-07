import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Renderizado procedural de la luna: iluminación suave, terminador curvo,
/// textura granular y cráteres con relieve. No depende de una imagen externa.
class MoonPainter extends CustomPainter {
  final double phase;
  MoonPainter(this.phase);

  static const _craters = <({double x, double y, double r, double a})>[
    (x: -0.38, y: -0.28, r: 0.12, a: 0.28),
    (x: -0.12, y: -0.42, r: 0.07, a: 0.22),
    (x: 0.14, y: -0.30, r: 0.16, a: 0.18),
    (x: 0.37, y: -0.12, r: 0.09, a: 0.25),
    (x: -0.28, y: 0.02, r: 0.18, a: 0.20),
    (x: 0.05, y: 0.08, r: 0.09, a: 0.30),
    (x: 0.30, y: 0.24, r: 0.14, a: 0.18),
    (x: -0.08, y: 0.35, r: 0.12, a: 0.24),
    (x: -0.42, y: 0.34, r: 0.06, a: 0.20),
    (x: 0.12, y: 0.43, r: 0.06, a: 0.26),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 3;
    final c = Offset(size.width / 2, size.height / 2);
    final circle = Rect.fromCircle(center: c, radius: r);
    final waxing = phase <= 0.5;
    final terminator = math.cos(2 * math.pi * phase);

    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawCircle(
      c,
      r + 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFB7C8D2).withOpacity(0.18),
            const Color(0xFF09131C).withOpacity(0.0),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r + 2)),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.28, -0.34),
          radius: 0.86,
          colors: const [
            Color(0xFFD7DCE0),
            Color(0xFF929BA2),
            Color(0xFF39434A),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(circle),
    );

    final mare = Paint()..blendMode = BlendMode.multiply;
    for (final spot in const [
      (x: -0.30, y: -0.06, r: 0.22),
      (x: 0.18, y: 0.12, r: 0.26),
      (x: 0.32, y: -0.32, r: 0.14),
      (x: -0.04, y: 0.34, r: 0.17),
    ]) {
      final center = c + Offset(spot.x * r, spot.y * r);
      mare.shader = RadialGradient(
        colors: [
          const Color(0xFF38434A).withOpacity(0.22),
          const Color(0xFF38434A).withOpacity(0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: spot.r * r));
      canvas.drawCircle(center, spot.r * r, mare);
    }

    for (final crater in _craters) {
      final center = c + Offset(crater.x * r, crater.y * r);
      final radius = crater.r * r;
      final shade = Paint()
        ..color = const Color(0xFF253138).withOpacity(crater.a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.1);
      canvas.drawCircle(center + Offset(radius * 0.08, radius * 0.10), radius, shade);
      canvas.drawCircle(
        center - Offset(radius * 0.10, radius * 0.12),
        radius * 0.82,
        Paint()..color = const Color(0xFFEDF0F0).withOpacity(crater.a * 0.52),
      );
      canvas.drawCircle(
        center,
        radius * 0.64,
        Paint()..color = const Color(0xFF4D5960).withOpacity(crater.a * 0.70),
      );
    }

    final shadow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: waxing
            ? [const Color(0xFF060C12).withOpacity(0.86), Colors.transparent]
            : [Colors.transparent, const Color(0xFF060C12).withOpacity(0.86)],
        stops: waxing
            ? [0.5 - terminator.abs() * 0.5, 0.78]
            : [0.22, 0.5 + terminator.abs() * 0.5],
      ).createShader(circle)
      ..blendMode = BlendMode.multiply;
    canvas.drawRect(circle, shadow);
    canvas.restore();

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFEEF5F6).withOpacity(0.38),
    );
  }

  @override
  bool shouldRepaint(MoonPainter old) => old.phase != phase;
}
