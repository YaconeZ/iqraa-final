import 'package:flutter/material.dart';

/// Gira el hijo hacia `degrees` por el camino más corto (sin saltos 359°→0°).
class SmoothRotation extends StatefulWidget {
  final double degrees;
  final Widget child;
  const SmoothRotation({super.key, required this.degrees, required this.child});
  @override
  State<SmoothRotation> createState() => _SmoothRotationState();
}

class _SmoothRotationState extends State<SmoothRotation> {
  late double _current = widget.degrees;

  @override
  void didUpdateWidget(SmoothRotation old) {
    super.didUpdateWidget(old);
    final delta = ((widget.degrees - _current + 540) % 360) - 180;
    _current += delta;
  }

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: _current / 360,
        duration: const Duration(milliseconds: 250),
        child: widget.child,
      );
}
