import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../settings_provider.dart';
import '../theme/app_theme.dart';

/// Carga única del shader de refracción. Si falla o el motor no lo soporta
/// (p. ej. sin Impeller), GlassSurface cae a desenfoque + borde de cristal.
class GlassShader {
  static ui.FragmentProgram? program;
  static Future<void> init() async {
    try {
      program = await ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag');
    } catch (_) {
      program = null;
    }
  }
}

// El borde refracta el contenido y mantiene el interior relativamente limpio,
// como una lente de cristal pulido.
const _kBlurSigma = 3.5;
const _kBand = 16.0; // px lógicos
const _kRefract = 5.0; // px lógicos
const _kDisperse = 0.012;

class GlassSurface extends ConsumerStatefulWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final Color tint;
  const GlassSurface({
    super.key,
    required this.child,
    this.radius = 16,
    this.padding,
    this.tint = const Color(0x1CEAF5FF),
  });

  @override
  ConsumerState<GlassSurface> createState() => _GlassSurfaceState();
}

class _GlassSurfaceState extends ConsumerState<GlassSurface> {
  ui.FragmentShader? _shader;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prog = GlassShader.program;
    if (prog != null) {
      _shader ??= prog.fragmentShader();
      final dpr = MediaQuery.devicePixelRatioOf(context);
      _shader!
        ..setFloat(2, widget.radius * dpr)
        ..setFloat(3, _kBand * dpr)
        ..setFloat(4, _kRefract * dpr)
        ..setFloat(5, _kDisperse);
    }
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(settingsProvider.select((s) => s.glass));
    final radius = BorderRadius.circular(widget.radius);

    if (!enabled) {
      return Container(
        padding: widget.padding,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: radius,
          border: Border.all(color: AppColors.divider),
        ),
        child: widget.child,
      );
    }

    final blur = ui.ImageFilter.blur(
      sigmaX: _kBlurSigma,
      sigmaY: _kBlurSigma,
      tileMode: TileMode.clamp,
    );
    final filter =
        _shader == null
            ? blur
            : ui.ImageFilter.compose(
              outer: ui.ImageFilter.shader(_shader!),
              inner: blur,
            );

    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: filter,
        child: CustomPaint(
          foregroundPainter: _GlassEdgePainter(widget.radius),
          child: Container(
            padding: widget.padding,
            color: widget.tint,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Borde de cristal: brillo especular blanco frío y reflejo azul muy sutil.
class _GlassEdgePainter extends CustomPainter {
  final double radius;
  _GlassEdgePainter(this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.6),
      Radius.circular(radius),
    );
    final edge =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.text.withOpacity(0.66),
              AppColors.text.withOpacity(0.08),
              AppColors.text.withOpacity(0.015),
              AppColors.gold.withOpacity(0.16),
            ],
            stops: const [0.0, 0.35, 0.65, 1.0],
          ).createShader(rect);
    canvas.drawRRect(rrect, edge);

    final inner = RRect.fromRectAndRadius(
      rect.deflate(2.2),
      Radius.circular(radius - 1.6),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.text.withOpacity(0.08),
    );

    // Brillo suave superior.
    final gloss = Rect.fromLTWH(0, 0, size.width, size.height * 0.5);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    canvas.drawRect(
      gloss,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.text.withOpacity(0.10),
            AppColors.text.withOpacity(0.0),
          ],
        ).createShader(gloss),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlassEdgePainter old) => old.radius != radius;
}
