import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Gira el hijo hacia `degrees` por el camino más corto (sin saltos 359°→0°).
class SmoothRotation extends StatefulWidget {
  final double degrees;
  final Widget child;
  const SmoothRotation({super.key, required this.degrees, required this.child});
  @override
  State<SmoothRotation> createState() => _SmoothRotationState();
}

class _SmoothRotationState extends State<SmoothRotation> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
  );
  late double _from = widget.degrees;
  late double _to = widget.degrees;

  double get _value => _from + (_to - _from) * Curves.easeOut.transform(_controller.value);

  @override
  void didUpdateWidget(SmoothRotation old) {
    super.didUpdateWidget(old);
    final current = _value;
    final delta = ((widget.degrees - current + 540) % 360) - 180;
    _from = current;
    _to = current + delta;
    _controller
      ..value = 0
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) => Transform.rotate(
          angle: _value * math.pi / 180,
          filterQuality: FilterQuality.low,
          child: child,
        ),
      );
}
