import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Logotipo de Iqra (caligrafía, PNG con fondo transparente) rodeado de pequeñas
/// estrellas que centellean. Se usa siempre en la barra superior en lugar del nombre
/// escrito. Respeta "reducir animaciones" del sistema (estrellas fijas).
class IqraLogo extends StatefulWidget {
  final double height;
  const IqraLogo({super.key, this.height = 46});

  @override
  State<IqraLogo> createState() => _IqraLogoState();
}

class _IqraLogoState extends State<IqraLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 9));
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose(); // sin temporizadores sueltos
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    return Semantics(
      label: 'Iqra',
      image: true,
      child: SizedBox(
        width: h * 3.6,
        height: h * 1.55,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _SparklePainter(_c, _reduce)),
                ),
              ),
            ),
            Image.asset(
              'assets/images/iqra_logo.png',
              height: h,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _Spark {
  final double ax, ay; // posición normalizada (-1..1) sobre una elipse alrededor del logo
  final double phase, speed, size, gold;
  const _Spark(this.ax, this.ay, this.phase, this.speed, this.size, this.gold);
}

class _SparklePainter extends CustomPainter {
  final Animation<double> t;
  final bool reduce;
  _SparklePainter(this.t, this.reduce) : super(repaint: t);

  static final List<_Spark> _sparks = () {
    final r = math.Random(21); // semilla fija: siempre la misma disposición
    const n = 18;
    return List.generate(n, (i) {
      final a = (i / n) * 2 * math.pi + (r.nextDouble() - 0.5) * 0.35;
      final rf = 0.62 + r.nextDouble() * 0.42;
      return _Spark(
        math.cos(a) * rf,
        math.sin(a) * rf,
        r.nextDouble(),
        r.nextBool() ? 1.0 : 2.0, // ciclos enteros por vuelta: el bucle no da saltos
        1.6 + r.nextDouble() * 2.2,
        r.nextDouble(),
      );
    });
  }();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width * 0.47, ry = size.height * 0.46;
    final p = reduce ? 0.0 : t.value;

    for (final s in _sparks) {
      final tw = reduce ? 0.75 : 0.5 + 0.5 * math.sin(2 * math.pi * (p * s.speed + s.phase));
      final a = tw * tw;
      if (a < 0.04) continue;
      final drift = reduce ? 0.0 : 1.6;
      final pos = c +
          Offset(
            s.ax * rx + math.sin(2 * math.pi * (p + s.phase)) * drift,
            s.ay * ry + math.cos(2 * math.pi * (p + s.phase)) * drift,
          );
      final r = s.size * (0.55 + 0.45 * tw);
      final color = Color.lerp(Colors.white, AppColors.goldLight, s.gold)!;

      canvas.drawCircle(pos, r * 2.6, Paint()..color = color.withOpacity(a * 0.16)); // halo
      final star = Path()
        ..moveTo(pos.dx, pos.dy - r * 1.7)
        ..lineTo(pos.dx + r * 0.38, pos.dy - r * 0.38)
        ..lineTo(pos.dx + r * 1.7, pos.dy)
        ..lineTo(pos.dx + r * 0.38, pos.dy + r * 0.38)
        ..lineTo(pos.dx, pos.dy + r * 1.7)
        ..lineTo(pos.dx - r * 0.38, pos.dy + r * 0.38)
        ..lineTo(pos.dx - r * 1.7, pos.dy)
        ..lineTo(pos.dx - r * 0.38, pos.dy - r * 0.38)
        ..close();
      canvas.drawPath(star, Paint()..color = color.withOpacity(a * 0.95));
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.reduce != reduce;
}
