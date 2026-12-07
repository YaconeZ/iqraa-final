import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/location_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/smooth_rotation.dart';
import '../../core/widgets/native_liquid_glass.dart';
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';
import '../home/home_screen.dart' show LocationNeeded;
import 'qibla_math.dart';

class QiblaScreen extends ConsumerWidget {
  const QiblaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context)!;
    final geo = ref.watch(geoProvider);
    // El fondo (imagen) lo dibuja el shell a pantalla completa; aquí solo el contenido.
    return geo.when(
      loading: () => const PageInsets(
        child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      ),
      error: (_, __) => PageInsets(
        child: LocationNeeded(onRetry: () => ref.invalidate(geoProvider)),
      ),
      data: (p) {
        // Rumbo y distancia: cálculo local, una sola vez por ubicación.
        final bearing = qiblaBearing(p.lat, p.lng);
        final km = distanceToKaabaKm(p.lat, p.lng).round();
        return ListView(
          padding: pagePadding(context),
          children: [
            Center(
              child: Text(
                t.qiblaDirection,
                style: const TextStyle(color: AppColors.text2),
              ),
            ),
            Center(
              child: Text(
                '${bearing.toStringAsFixed(1)}°',
                style: const TextStyle(fontSize: 36, color: AppColors.gold),
              ),
            ),
            const SizedBox(height: 16),
            _Dial(bearing: bearing),
            const SizedBox(height: 16),
            Center(
              child: Text(
                t.distanceToMecca(km.toString()),
                style: const TextStyle(color: AppColors.text2),
              ),
            ),
            if (p.name != null)
              Center(
                child: Text(
                  p.name!,
                  style: const TextStyle(color: AppColors.text2, fontSize: 12),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                t.compassNote,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.text2, fontSize: 11),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Reading {
  final double? heading;
  final double? accuracy;
  const _Reading(this.heading, this.accuracy);
}

/// Brújula. Ahorro de sensor y CPU:
///  - se suscribe al magnetómetro solo si la pestaña está visible y la app en primer plano;
///  - limita las lecturas (≥50 ms) e ignora cambios < 0,7°;
///  - solo se reconstruye el dial, no la pantalla.
class _Dial extends StatefulWidget {
  final double bearing;
  const _Dial({required this.bearing});
  @override
  State<_Dial> createState() => _DialState();
}

class _DialState extends State<_Dial> with WidgetsBindingObserver {
  final ValueNotifier<_Reading?> _reading = ValueNotifier(null);
  late final bool _available = FlutterCompass.events != null;
  StreamSubscription<CompassEvent>? _sub;
  bool _visible = true, _foreground = true;
  DateTime _last = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (!_available) return;
    if (_visible && _foreground) {
      _sub ??= FlutterCompass.events!.listen(_onEvent);
    } else {
      _sub?.cancel();
      _sub = null;
    }
  }

  static double _angDiff(double a, double b) =>
      ((a - b + 540) % 360 - 180).abs();

  void _onEvent(CompassEvent e) {
    final now = DateTime.now();
    final prev = _reading.value;
    if (prev != null) {
      if (now.difference(_last).inMilliseconds < 50) return;
      final h = e.heading, ph = prev.heading;
      if (h != null &&
          ph != null &&
          _angDiff(h, ph) < 0.7 &&
          prev.accuracy == e.accuracy)
        return;
    }
    _last = now;
    _reading.value = _Reading(e.heading, e.accuracy);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sub?.cancel();
    _reading.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    if (!_available) return Center(child: Text(t.compassUnavailable));
    return ValueListenableBuilder<_Reading?>(
      valueListenable: _reading,
      builder: (context, r, _) {
        final heading = r?.heading;
        final unreliable =
            r != null &&
            (heading == null || (r.accuracy != null && r.accuracy! > 15));
        final h = heading ?? 0;
        final diff = ((widget.bearing - h + 540) % 360) - 180;
        final aligned = heading != null && diff.abs() < 3;
        return Column(
          children: [
            NativeLiquidGlass(
              glassId: 'qibla_compass',
              radius: 140,
              child: SizedBox(
                width: 280,
                height: 280,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size.square(280),
                      painter: _CompassFacePainter(aligned: aligned),
                    ),
                    SmoothRotation(
                      degrees: -h,
                      child: CustomPaint(
                        size: const Size.square(250),
                        painter: const _CompassTicksPainter(),
                      ),
                    ),
                    SmoothRotation(
                      degrees: widget.bearing - h,
                      child: const CustomPaint(
                        size: Size.square(230),
                        painter: _QiblaNeedlePainter(),
                      ),
                    ),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.text,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.gold.withOpacity(0.6),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (aligned)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  t.qiblaAligned,
                  style: const TextStyle(color: AppColors.goldLight),
                ),
              ),
            if (unreliable)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  t.compassCalibrate,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orangeAccent),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CompassFacePainter extends CustomPainter {
  final bool aligned;
  const _CompassFacePainter({required this.aligned});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;
    final ring =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = aligned ? 2.8 : 1.4
          ..color = (aligned ? AppColors.goldLight : AppColors.text)
              .withOpacity(0.56);
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(
      center,
      radius - 18,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.text.withOpacity(0.12),
    );
    canvas.drawCircle(
      center,
      42,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.gold.withOpacity(0.18),
    );
  }

  @override
  bool shouldRepaint(_CompassFacePainter old) => old.aligned != aligned;
}

class _CompassTicksPainter extends CustomPainter {
  const _CompassTicksPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 18;
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 72; i++) {
      final angle = i * math.pi / 36;
      final major = i % 9 == 0;
      final inner = radius - (major ? 16 : 8);
      tick
        ..strokeWidth = major ? 2.2 : 1
        ..color = AppColors.text.withOpacity(major ? 0.62 : 0.22);
      canvas.drawLine(
        center + Offset(math.sin(angle) * inner, -math.cos(angle) * inner),
        center + Offset(math.sin(angle) * radius, -math.cos(angle) * radius),
        tick,
      );
    }
    const labels = <String, double>{'N': 0, 'E': 90, 'S': 180, 'W': 270};
    for (final entry in labels.entries) {
      final angle = entry.value * math.pi / 180;
      final position =
          center +
          Offset(
            math.sin(angle) * (radius - 30),
            -math.cos(angle) * (radius - 30),
          );
      final tp = TextPainter(
        text: TextSpan(
          text: entry.key,
          style: TextStyle(
            color: entry.key == 'N' ? AppColors.goldLight : AppColors.text2,
            fontSize: entry.key == 'N' ? 17 : 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, position - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_CompassTicksPainter old) => false;
}

class _QiblaNeedlePainter extends CustomPainter {
  const _QiblaNeedlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final path =
        Path()
          ..moveTo(center.dx, center.dy - 88)
          ..lineTo(center.dx + 13, center.dy + 14)
          ..lineTo(center.dx, center.dy + 5)
          ..lineTo(center.dx - 13, center.dy + 14)
          ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.goldLight
        ..style = PaintingStyle.fill,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy + 10),
      Offset(center.dx, center.dy + 62),
      Paint()
        ..color = AppColors.gold.withOpacity(0.28)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_QiblaNeedlePainter old) => false;
}
