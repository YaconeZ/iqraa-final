import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Reserva el espacio de una superficie y registra sus coordenadas para que
/// MainActivity coloque encima una instancia real de AndroidLiquidGlassView.
class NativeLiquidGlass extends StatefulWidget {
  final String glassId;
  final double radius;
  final Widget child;

  const NativeLiquidGlass({
    super.key,
    required this.glassId,
    required this.child,
    this.radius = 24,
  });

  @override
  State<NativeLiquidGlass> createState() => _NativeLiquidGlassState();
}

class _NativeLiquidGlassState extends State<NativeLiquidGlass> {
  static const _channel = MethodChannel('iqra/liquid_glass');
  final _key = GlobalKey();
  bool _scheduled = false;
  bool _registered = false;
  Timer? _trackingTimer;
  int _trackingTicks = 0;
  ScrollPosition? _scroll;

  // Sigue el scroll del contenedor (ListView) para que el cristal nativo
  // se mueva con la tarjeta.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pos = Scrollable.maybeOf(context)?.position;
    if (!identical(pos, _scroll)) {
      _scroll?.removeListener(_scheduleReport);
      _scroll = pos;
      _scroll?.addListener(_scheduleReport);
    }
  }

  @override
  void initState() {
    super.initState();
    _scheduleReport();
    _beginTracking();
  }

  @override
  void didUpdateWidget(covariant NativeLiquidGlass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.glassId != widget.glassId ||
        oldWidget.radius != widget.radius) {
      _scheduleReport();
      _beginTracking();
    }
  }

  void _beginTracking() {
    _trackingTimer?.cancel();
    _trackingTicks = 0;
    _trackingTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || !TickerMode.of(context) || _trackingTicks++ >= 36) {
        _trackingTimer?.cancel();
        _trackingTimer = null;
        return;
      }
      _scheduleReport();
    });
  }

  void _stopTracking() {
    _trackingTimer?.cancel();
    _trackingTimer = null;
  }

  void _scheduleReport() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      if (!TickerMode.of(context)) return;
      final renderObject = _key.currentContext?.findRenderObject();
      if (renderObject is! RenderBox || !renderObject.hasSize) return;
      final origin = renderObject.localToGlobal(Offset.zero);
      _channel
          .invokeMethod<void>('registerGlassRegion', {
            'id': widget.glassId,
            'left': origin.dx,
            'top': origin.dy,
            'width': renderObject.size.width,
            'height': renderObject.size.height,
            'radius': widget.radius,
          })
          .catchError((_) {});
      _registered = true;
    });
  }

  void _unregister() {
    if (!_registered) return;
    _registered = false;
    _stopTracking();
    _channel
        .invokeMethod<void>('unregisterGlassRegion', {'id': widget.glassId})
        .catchError((_) {});
  }

  bool _onScroll(ScrollNotification _) {
    _scheduleReport();
    return false;
  }

  @override
  void dispose() {
    _scroll?.removeListener(_scheduleReport);
    _stopTracking();
    _unregister();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (TickerMode.of(context)) {
      _scheduleReport();
      _beginTracking();
    } else {
      _stopTracking();
      _unregister();
    }
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: KeyedSubtree(key: _key, child: widget.child),
    );
  }
}
