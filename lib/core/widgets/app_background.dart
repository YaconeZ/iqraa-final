import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Fondo oscuro con resplandores azulados muy tenues y estrellas geométricas
/// sutiles: da al cristal algo que refractar sin recargar el diseño.
class AppBackground extends StatelessWidget {
  final Widget child;
  final bool showMotif;
  const AppBackground({super.key, required this.child, this.showMotif = true});

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _BgPainter(showMotif: showMotif),
          ),
        ),
        child,
      ]);
}

class _BgPainter extends CustomPainter {
  final bool showMotif;
  const _BgPainter({required this.showMotif});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.bg);

    void glow(Offset c, double r, double opacity) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = RadialGradient(
            colors: [AppColors.gold.withOpacity(opacity), AppColors.gold.withOpacity(0)],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    glow(Offset(size.width * 0.1, size.height * 0.1), size.width * 0.9, 0.16);
    glow(Offset(size.width * 0.95, size.height * 0.85), size.width * 0.9, 0.12);

    if (!showMotif) return;

    const spacing = 72.0;
    const r = 24.0;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AppColors.goldLight.withOpacity(0.08);

    Path square(Offset c, double a) {
      final p = Path();
      for (var i = 0; i < 4; i++) {
        final ang = a + i * math.pi / 2;
        final pt = c + Offset(math.cos(ang), math.sin(ang)) * r;
        i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      return p..close();
    }

    for (var y = spacing / 2; y < size.height + spacing; y += spacing) {
      for (var x = spacing / 2; x < size.width + spacing; x += spacing) {
        final c = Offset(x, y);
        canvas.drawPath(square(c, math.pi / 4), stroke);
        canvas.drawPath(square(c, 0), stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_BgPainter old) => old.showMotif != showMotif;
}
