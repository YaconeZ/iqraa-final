import 'package:flutter/material.dart';
import 'glass_surface.dart';
import 'native_liquid_glass.dart';

/// Tarjeta con efecto liquid glass (o tarjeta sólida si se desactiva en Ajustes).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color tint;
  final bool nativeGlass;
  final String? glassId;
  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius = 24,
    this.tint = const Color(0x1CEAF5FF),
    this.nativeGlass = false,
    this.glassId,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding ?? EdgeInsets.zero, child: child);
    final surface =
        nativeGlass
            ? NativeLiquidGlass(
              glassId: glassId ?? 'app-card-${identityHashCode(this)}',
              radius: radius,
              child: content,
            )
            : GlassSurface(radius: radius, tint: tint, child: content);
    return Container(margin: margin, child: surface);
  }
}
