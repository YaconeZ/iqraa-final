import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class MoonPainter extends CustomPainter {
  final double phase; // 0..1
  MoonPainter(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = Offset(size.width / 2, size.height / 2);
    final circle = Rect.fromCircle(center: c, radius: r);
    final dark = Paint()..color = const Color(0xFF222018);
    final lit = Paint()..color = AppColors.goldLight;

    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.drawRect(circle, dark);
    final waxing = phase <= 0.5;
    final half = waxing
        ? Rect.fromLTWH(c.dx, c.dy - r, r, 2 * r)
        : Rect.fromLTWH(c.dx - r, c.dy - r, r, 2 * r);
    canvas.drawRect(half, lit);
    final k = math.cos(2 * math.pi * phase); // 1 nueva .. -1 llena
    final ellipse = Rect.fromCenter(center: c, width: 2 * r * k.abs(), height: 2 * r);
    canvas.drawOval(ellipse, k > 0 ? dark : lit);
    canvas.restore();

    canvas.drawCircle(c, r,
        Paint()..style = PaintingStyle.stroke..color = AppColors.divider);
  }

  @override
  bool shouldRepaint(MoonPainter old) => old.phase != phase;
}
