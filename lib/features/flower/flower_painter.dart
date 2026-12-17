import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'flower_engine.dart' show smoothstep, clamp01;
import 'flower_identity.dart';
import 'sky.dart';

// ---------------------------------------------------------------------------------------
// CONSTANTES BOTÁNICAS — idénticas para todos los usuarios y en todos los estados.
// Ningún parámetro del painter (marchitamiento, vitalidad, identidad) las modifica: el tallo,
// las hojas y la tierra nunca cambian de color. Solo cambian los pétalos (y, al morir, el centro).
// ---------------------------------------------------------------------------------------
const Color kStemColor = Color(0xFF4C9A5E);
const Color kStemHighlight = Color(0xFF86C497);
const Color kLeafBaseColor = Color(0xFF3A8A55);
const Color kLeafTipColor = Color(0xFF7CC293);
const Color kLeafVeinColor = Color(0xFF1F5033);
const Color kSepalColor = Color(0xFF3A7048);
const Color kFlowerCenterColor = Color(0xFFE9C46A);
const Color kSoilTop = Color(0xFF2B1B13);
const Color kSoilMid = Color(0xFF1B110C);
const Color kSoilDeep = Color(0xFF0B0706);
const Color kRootColor = Color(0xFFD9C7A5);
const Color kGrassA = Color(0xFF3F8F4F);
const Color kGrassB = Color(0xFF2C6B3A);

Color _a(Color c, double o) => c.withAlpha((clamp01(o) * 255).round());
Color _lerp(Color a, Color b, double t) => Color.lerp(a, b, clamp01(t))!;
Color _shade(Color c, double k) => _lerp(c, const Color(0xFF000000), k);
Color _tint(Color c, double k) => _lerp(c, const Color(0xFFFFFFFF), k);

/// Degradados SIEMPRE con posiciones explícitas: Flutter exige `colorStops` si hay más de 2 colores.
List<double> _evenStops(int n) => [for (var i = 0; i < n; i++) i / (n - 1)];

ui.Shader _lin(Offset a, Offset b, List<Color> cs, [List<double>? stops]) =>
    ui.Gradient.linear(a, b, cs, cs.length == 2 ? stops : (stops ?? _evenStops(cs.length)));

ui.Shader _rad(Offset c, double r, List<Color> cs, [List<double>? stops]) =>
    ui.Gradient.radial(c, r, cs, cs.length == 2 ? stops : (stops ?? _evenStops(cs.length)));

Offset _bez(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
  final u = 1 - t;
  return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t);
}

Color _multiLerp(List<Color> cols, double t) {
  if (cols.length == 1) return cols.first;
  final x = clamp01(t) * (cols.length - 1);
  final i = math.min(x.floor(), cols.length - 2);
  return _lerp(cols[i], cols[i + 1], x - i);
}

// ------------------------------------------------------------------ datos deterministas

class _P {
  final double a, b, c, d;
  const _P(this.a, this.b, this.c, this.d);
}

List<_P> _gen(int seed, int n, _P Function(math.Random r) f) {
  final r = math.Random(seed);
  return [for (var i = 0; i < n; i++) f(r)];
}

final List<_P> _specks = _gen(11, 150, (r) => _P(r.nextDouble(), r.nextDouble(), 0.7 + r.nextDouble() * 1.8, r.nextInt(3).toDouble() + (0.18 + r.nextDouble() * 0.3) * 0.01));
final List<_P> _stars = _gen(23, 70, (r) => _P(r.nextDouble(), r.nextDouble() * 0.82, 0.6 + r.nextDouble() * 1.4, r.nextDouble() * 6.28));
final List<_P> _clouds = _gen(31, 5, (r) => _P(r.nextDouble(), 0.08 + r.nextDouble() * 0.30, 0.7 + r.nextDouble() * 0.8, 0.4 + r.nextDouble() * 0.9));
final List<_P> _blades = _gen(41, 44, (r) => _P(r.nextDouble(), 7 + r.nextDouble() * 12, r.nextDouble() * 6.28, r.nextDouble() - 0.5));
final List<_P> _glints = _gen(53, 16, (r) => _P(r.nextDouble() * 6.28, 0.75 + r.nextDouble() * 0.85, r.nextDouble() * 6.28, 1.0 + r.nextInt(3).toDouble()));

/// Media luna: se construye una sola vez (centrada en el origen) y se reutiliza en cada fotograma.
final Path _moonCrescent = ui.Path.combine(
  ui.PathOperation.difference,
  Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 20)),
  Path()..addOval(Rect.fromCircle(center: const Offset(10, -3.6), radius: 17.2)),
);

/// Capas estáticas en caché: la tierra y las colinas solo cambian con el tamaño de la pantalla
/// (y la tierra, mientras cae la semilla). Antes se reconstruían ~100 trazos en cada fotograma.
class _SceneCache {
  static Size? size;
  static double? landed;
  static ui.Picture? soil;
  static Path? hillFar, hillNear;
}

/// Escena de la flor: cielo según la hora, colinas, tierra y una sola especie de planta.
///
/// - [growth] 0-100: semilla → brote → capullo → flor abierta → flor plena.
/// - [wilt] 0-1: los PÉTALOS pierden saturación, se arquean y caen (reversible).
/// - [dead] 0-1: la flor muere (sin pétalos); vuelve con constancia.
/// - [vitality] 0-1: viveza del color de los pétalos (con 1.0 y flor plena: color intenso + brillo).
/// - [plant] 0-1: la semilla cae a la tierra (la primera vez).
/// - [time]: reloj ambiental (0-1 en bucle de 24 s). [calm]: movimiento reducido.
/// - [riseMin]/[setMin]: amanecer y atardecer del lugar (minutos). [hourOverride]: vista previa.
class FlowerPainter extends CustomPainter {
  final double growth, wilt, dead, vitality, plant;
  final FlowerIdentity identity;
  final Animation<double> time;
  final bool calm;
  final double? riseMin, setMin, hourOverride;
  final int tick;
  final List<Color> _cols;

  FlowerPainter({
    required this.growth,
    required this.wilt,
    required this.dead,
    required this.vitality,
    required this.plant,
    required this.identity,
    required this.time,
    this.calm = false,
    this.riseMin,
    this.setMin,
    this.hourOverride,
    this.tick = 0,
    Listenable? repaintOn,
  })  : _cols = [for (final c in identity.colors) Color(c)],
        super(repaint: repaintOn ?? time);

  @override
  void paint(Canvas canvas, Size size) {
    try {
      _paintScene(canvas, size);
    } catch (e, st) {
      debugPrint('FlowerPainter: $e\n$st');
      _paintError(canvas, size, e);
    }
  }

  /// Si algo falla al dibujar, se ve el motivo en la propia pantalla (en vez de quedar en blanco).
  void _paintError(Canvas canvas, Size size, Object error) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF070B12));
    final tp = TextPainter(
      text: TextSpan(
        text: 'Error al dibujar la flor:\n$error',
        style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 12, height: 1.3),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 16,
      ellipsis: '…',
    )..layout(maxWidth: math.max(40, size.width - 40));
    tp.paint(canvas, Offset(20, size.height * 0.28));
  }

  void _paintScene(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final phase = calm ? 0.0 : time.value * math.pi * 2; // bucle exacto de 24 s
    final soilTop = h * 0.76;
    final cx = w * 0.5;
    final g = clamp01(growth / 100);

    if (_SceneCache.size != size) {
      _SceneCache.soil?.dispose();
      _SceneCache.soil = null;
      _SceneCache.hillFar = null;
      _SceneCache.hillNear = null;
      _SceneCache.landed = null;
      _SceneCache.size = size;
    }
    final minutes = hourOverride != null ? hourOverride! * 60 : minutesOfDay(DateTime.now());
    final sky = skyAt(minutes, riseMin: riseMin, setMin: setMin);

    final sproutP = smoothstep(0.03, 0.22, g); // a las ~3 h asoma el tallo; a las ~5 h ya es notable
    final budP = smoothstep(0.18, 0.45, g);
    final openP = smoothstep(0.42, 0.80, g);
    final fullP = smoothstep(0.72, 1.0, g);
    final w01 = clamp01(wilt);
    final d01 = clamp01(dead);
    final landed = smoothstep(0.7, 1.0, clamp01(plant));
    // Viveza de los pétalos: cuanto menor la vitalidad, más apagados (la identidad nunca desaparece).
    final dim = (((1 - vitality) * 0.9) + w01 * 0.25).clamp(0.0, 0.62).toDouble();
    final vivid = smoothstep(0.9, 1.0, vitality) * fullP * (1 - w01);

    _sky(canvas, size, soilTop, cx, phase, sky);
    _hills(canvas, size, soilTop, sky);
    _soilCached(canvas, size, soilTop, cx, landed);
    _grass(canvas, size, soilTop, phase);
    _roots(canvas, soilTop, cx, sproutP, h, landed);
    _plantShadow(canvas, soilTop, cx, sproutP, landed);
    _seed(canvas, soilTop, cx, h, sproutP);
    if (sproutP > 0.004 && landed > 0.01) {
      _plant(canvas, size, soilTop, cx, phase,
          sproutP: sproutP, budP: budP, openP: openP, fullP: fullP, wilt: w01, dead: d01, dim: dim, vivid: vivid, landed: landed);
    }
    _mound(canvas, soilTop, cx, landed);
  }

  // ---------------------------------------------------------------- cielo

  void _sky(Canvas canvas, Size size, double soilTop, double cx, double phase, SkyState sky) {
    final w = size.width;
    const nightTop = Color(0xFF02040C), nightMid = Color(0xFF0A1530), nightBot = Color(0xFF16284A);
    const dayTop = Color(0xFF2C6CB4), dayMid = Color(0xFF6FAEE0), dayBot = Color(0xFFCBE6F6);
    final d = sky.day;
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = _lin(Offset.zero, Offset(0, soilTop), [_lerp(nightTop, dayTop, d), _lerp(nightMid, dayMid, d), _lerp(nightBot, dayBot, d)], const [0.0, 0.55, 1.0]),
    );
    // Colores cálidos del amanecer y del atardecer junto al horizonte.
    if (sky.twilight > 0.02) {
      const warm = Color(0xFFFF9B5E);
      canvas.drawRect(
        Rect.fromLTRB(0, soilTop * 0.35, w, soilTop),
        Paint()..shader = _lin(Offset(0, soilTop * 0.35), Offset(0, soilTop), [_a(warm, 0), _a(warm, 0.62 * sky.twilight)]),
      );
      const rose = Color(0xFFC9708A);
      canvas.drawRect(
        Rect.fromLTRB(0, soilTop * 0.15, w, soilTop * 0.7),
        Paint()..shader = _lin(Offset(0, soilTop * 0.15), Offset(0, soilTop * 0.7), [_a(rose, 0), _a(rose, 0.22 * sky.twilight)]),
      );
    }
    // Estrellas.
    final starA = math.pow(1 - d, 1.6).toDouble();
    if (starA > 0.02) {
      for (final s in _stars) {
        final tw = calm ? 1.0 : 0.65 + 0.35 * math.sin(phase * 3 + s.d);
        canvas.drawCircle(Offset(s.a * w, s.b * soilTop), s.c * 0.9, Paint()..color = _a(const Color(0xFFF1F8FF), 0.85 * starA * tw));
      }
    }
    // Luna creciente (de noche) y sol (de día).
    final moonA = clamp01((1 - d) * 1.2);
    if (moonA > 0.02) {
      final p = sky.moonP;
      final c = Offset(w * (0.12 + 0.76 * p), soilTop * 0.62 - math.sin(math.pi * p) * soilTop * 0.46);
      const r = 20.0;
      canvas.drawCircle(c, r * 4.2, Paint()..shader = _rad(c, r * 4.2, [_a(const Color(0xFFBFDDF4), 0.20 * moonA), _a(const Color(0xFFBFDDF4), 0)]));
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.drawPath(_moonCrescent, Paint()..color = _a(const Color(0xFFF2EEDC), 0.95 * moonA));
      canvas.restore();
    }
    final sp = sky.sunP;
    if (sp != null && d > 0.02) {
      final c = Offset(w * (0.10 + 0.80 * sp), soilTop * 0.74 - math.sin(math.pi * sp) * soilTop * 0.55);
      final warmSun = _lerp(const Color(0xFFFFF2C2), const Color(0xFFFF9A55), sky.twilight);
      canvas.drawCircle(c, 110, Paint()..shader = _rad(c, 110, [_a(warmSun, 0.55 * d), _a(warmSun, 0)]));
      canvas.drawCircle(c, 20, Paint()..color = _a(_tint(warmSun, 0.25), d));
    }
    // Nubes suaves y lentas.
    for (final cl in _clouds) {
      final drift = calm ? 0.0 : (time.value * cl.d * 0.35);
      final x = ((cl.a + drift) % 1.25 - 0.12) * w;
      final y = cl.b * soilTop;
      final col = _lerp(const Color(0xFF3A4E73), const Color(0xFFFFFFFF), d);
      final alpha = 0.10 + 0.22 * d;
      for (var i = 0; i < 4; i++) {
        final r = (26 + (i % 2) * 12) * cl.c;
        final o = Offset(x + (i - 1.5) * 26 * cl.c, y + ((i % 2) * 6 - 3) * cl.c);
        canvas.drawCircle(o, r, Paint()..shader = _rad(o, r, [_a(col, alpha), _a(col, 0)]));
      }
    }
  }

  void _hills(Canvas canvas, Size size, double soilTop, SkyState sky) {
    final w = size.width;
    final d = sky.day;
    final far = _lerp(const Color(0xFF0A1424), const Color(0xFF5E93B8), d);
    final near = _lerp(const Color(0xFF07101A), const Color(0xFF3D7A63), d);
    Path hill(double amp, double base, double f, double ph) {
      final p = Path()..moveTo(0, soilTop);
      for (double x = 0; x <= w + 8; x += 8) {
        p.lineTo(x, soilTop - base - math.sin(x * f + ph) * amp - math.sin(x * f * 2.3 + ph * 1.7) * amp * 0.35);
      }
      p.lineTo(w, soilTop);
      p.close();
      return p;
    }

    if (_SceneCache.hillFar == null) {
      _SceneCache.hillFar = hill(16, 56, 0.011, 1.0);
      _SceneCache.hillNear = hill(12, 30, 0.017, 3.0);
    }
    canvas.drawPath(_SceneCache.hillFar!, Paint()..color = far);
    canvas.drawPath(_SceneCache.hillNear!, Paint()..color = near);
  }

  // ---------------------------------------------------------------- tierra

  double _surfaceY(double x, double soilTop, double cx, double moundH) {
    final d = (x - cx) / 44;
    return soilTop + math.sin(x * 0.031) * 2.6 + math.sin(x * 0.0117 + 1) * 2.0 - moundH * math.exp(-d * d);
  }

  void _soilCached(Canvas canvas, Size size, double soilTop, double cx, double landed) {
    final stale = _SceneCache.soil == null || _SceneCache.landed == null || (_SceneCache.landed! - landed).abs() > 0.004;
    if (stale) {
      final rec = ui.PictureRecorder();
      _soil(Canvas(rec), size, soilTop, cx, landed);
      _SceneCache.soil?.dispose();
      _SceneCache.soil = rec.endRecording();
      _SceneCache.landed = landed;
    }
    canvas.drawPicture(_SceneCache.soil!);
  }

  void _soil(Canvas canvas, Size size, double soilTop, double cx, double landed) {
    final w = size.width, h = size.height;
    final moundH = 10.0 * landed;
    final path = Path()..moveTo(0, h);
    path.lineTo(0, _surfaceY(0, soilTop, cx, moundH));
    for (double x = 6; x <= w + 6; x += 6) {
      path.lineTo(x, _surfaceY(x, soilTop, cx, moundH));
    }
    path.lineTo(w, h);
    path.close();
    canvas.drawPath(path, Paint()..shader = _lin(Offset(0, soilTop - 10), Offset(0, h), const [kSoilTop, kSoilMid, kSoilDeep], const [0.0, 0.5, 1.0]));
    canvas.save();
    canvas.clipPath(path);
    final strata = Paint()
      ..color = _a(const Color(0xFF000000), 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 1; i <= 4; i++) {
      final y = soilTop + (h - soilTop) * (i / 5.0);
      final p = Path()..moveTo(0, y);
      for (double x = 0; x <= w; x += 12) {
        p.lineTo(x, y + math.sin(x * 0.02 + i * 1.7) * 3);
      }
      canvas.drawPath(p, strata);
    }
    const tones = [Color(0xFF5A3D2B), Color(0xFF3A271C), Color(0xFF6F5240)];
    for (final s in _specks) {
      final tone = s.d.floor().clamp(0, 2).toInt();
      final alpha = (s.d - s.d.floor()) * 100;
      canvas.drawCircle(Offset(s.a * w, soilTop + s.b * (h - soilTop)), s.c, Paint()..color = _a(tones[tone], alpha));
    }
    canvas.restore();
    final rim = Path()..moveTo(0, _surfaceY(0, soilTop, cx, moundH));
    for (double x = 6; x <= w + 6; x += 6) {
      rim.lineTo(x, _surfaceY(x, soilTop, cx, moundH));
    }
    canvas.drawPath(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = _a(const Color(0xFF8A6A52), 0.55),
    );
  }

  void _grass(Canvas canvas, Size size, double soilTop, double phase) {
    final w = size.width;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final b in _blades) {
      final x = b.a * w;
      // La hierba no crece justo donde está la planta.
      if ((x - w * 0.5).abs() < 36) continue;
      final y = _surfaceY(x, soilTop, w * 0.5, 0) + 1;
      final len = b.b;
      final sway = calm ? 0.0 : math.sin(phase * 2 + b.c) * 3.0;
      paint
        ..strokeWidth = 1.3
        ..color = _a(b.d > 0 ? kGrassA : kGrassB, 0.9);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + b.d * 8 + sway * 0.4, y - len * 0.55, x + b.d * 14 + sway, y - len),
        paint,
      );
    }
  }

  void _mound(Canvas canvas, double soilTop, double cx, double landed) {
    // Tierra removida alrededor de la base: cubre la parte baja de la semilla.
    if (landed <= 0) return;
    final p = Path()
      ..moveTo(cx - 34, soilTop + 10)
      ..quadraticBezierTo(cx - 16, soilTop - 7 * landed, cx, soilTop - 7.5 * landed)
      ..quadraticBezierTo(cx + 16, soilTop - 7 * landed, cx + 34, soilTop + 10)
      ..close();
    canvas.drawPath(p, Paint()..color = kSoilTop);
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _a(const Color(0xFF8A6A52), 0.4),
    );
  }

  void _roots(Canvas canvas, double soilTop, double cx, double sproutP, double h, double landed) {
    if (sproutP <= 0.02) return;
    final len = (h * 0.045 + h * 0.07 * sproutP) * landed;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = _a(kRootColor, 0.40);
    const angles = [-0.95, -0.5, -0.12, 0.2, 0.55, 0.95];
    for (var i = 0; i < angles.length; i++) {
      final a = angles[i];
      final l = len * (0.55 + 0.45 * ((i % 3) / 2.0));
      final end = Offset(cx + math.sin(a) * l, soilTop + 6 + math.cos(a) * l);
      final ctrl = Offset(cx + math.sin(a) * l * 0.2, soilTop + 6 + l * 0.55);
      paint.strokeWidth = 1.2 + (1 - a.abs()) * 0.9;
      canvas.drawPath(
        Path()
          ..moveTo(cx, soilTop + 4)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, end.dx, end.dy),
        paint,
      );
    }
  }

  void _plantShadow(Canvas canvas, double soilTop, double cx, double sproutP, double landed) {
    final rx = (22 + 30 * sproutP) * landed;
    if (rx <= 1) return;
    // Tres óvalos concéntricos y translúcidos: parece difuminado y no cuesta un desenfoque por fotograma.
    for (var i = 0; i < 3; i++) {
      final k = 1 - i * 0.28;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx + rx * 0.25, soilTop + 3), width: rx * 2 * k, height: rx * 0.34 * k),
        Paint()..color = _a(const Color(0xFF000000), 0.16),
      );
    }
  }

  // ---------------------------------------------------------------- semilla

  /// La semilla: grande y con volumen para que se aprecie. Cae a la tierra la primera vez y
  /// se queda medio enterrada hasta que el brote ya está firme.
  void _seed(Canvas canvas, double soilTop, double cx, double h, double sproutP) {
    final a = 1 - smoothstep(0.25, 0.85, sproutP);
    if (a <= 0.01) return;
    final fall = Curves.easeIn.transform(clamp01(plant / 0.7));
    final cy = ui.lerpDouble(soilTop - h * 0.30, soilTop - 8, fall)!;
    final rot = -0.5 + (1 - fall) * 2.4;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(rot);
    final body = Path()
      ..moveTo(0, -21)
      ..cubicTo(15, -11, 14, 12, 0, 21)
      ..cubicTo(-14, 12, -15, -11, 0, -21)
      ..close();
    canvas.drawPath(
      body,
      Paint()..shader = _lin(const Offset(-13, -19), const Offset(13, 19), [_a(const Color(0xFFDDB88A), a), _a(const Color(0xFFA57443), a), _a(const Color(0xFF5C3A20), a)]),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _a(const Color(0xFF3B2414), 0.55 * a),
    );
    // Surco central y brillo.
    canvas.drawPath(
      Path()
        ..moveTo(0, -17)
        ..quadraticBezierTo(4, 0, 0, 17),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _a(const Color(0xFF3B2414), 0.40 * a),
    );
    canvas.save();
    canvas.rotate(-0.25);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-5, -8), width: 5, height: 13), Paint()..color = _a(const Color(0xFFFFFFFF), 0.30 * a));
    canvas.restore();
    canvas.restore();
  }

  // ---------------------------------------------------------------- planta

  void _plant(
    Canvas canvas,
    Size size,
    double soilTop,
    double cx,
    double phase, {
    required double sproutP,
    required double budP,
    required double openP,
    required double fullP,
    required double wilt,
    required double dead,
    required double dim,
    required double vivid,
    required double landed,
  }) {
    final w = size.width, h = size.height;
    final stemMax = math.min(h * 0.46, w * 1.05);
    final stemH = stemMax * (0.03 + 0.97 * Curves.easeOut.transform(sproutP)) * landed;
    final sway = (math.sin(phase * 3) * 0.6 + math.sin(phase * 5 + 1) * 0.4) * 0.035;

    final base = Offset(cx, soilTop + 2);
    final head = Offset(cx + sway * stemH * 0.9, soilTop - stemH);
    final c1 = Offset(cx - stemH * 0.06 + sway * stemH * 0.2, soilTop - stemH * 0.38);
    final c2 = Offset(head.dx - stemH * 0.04, head.dy + stemH * 0.30);

    final stemW = ui.lerpDouble(2.2, 6.5, sproutP)!;
    final stem = Path()
      ..moveTo(base.dx, base.dy)
      ..cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, head.dx, head.dy);
    canvas.drawPath(
      stem,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stemW
        ..color = kStemColor,
    );
    canvas.drawPath(
      stem.shift(Offset(-stemW * 0.18, 0)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stemW * 0.28
        ..color = _a(kStemHighlight, 0.35),
    );

    // Hojas: (posición en el tallo, lado, aparece en, tamaño).
    const leafSpecs = <(double, double, double, double)>[
      (0.22, -1.0, 0.04, 0.12),
      (0.22, 1.0, 0.04, 0.12),
      (0.34, -1.0, 0.18, 0.17),
      (0.46, 1.0, 0.34, 0.19),
      (0.58, -1.0, 0.54, 0.16),
      (0.70, 1.0, 0.74, 0.13),
    ];
    for (final s in leafSpecs) {
      final k = smoothstep(s.$3, s.$3 + 0.25, sproutP) * landed;
      if (k <= 0.01) continue;
      final p = _bez(base, c1, c2, head, s.$1);
      final len = stemMax * s.$4 * k;
      final angle = s.$2 < 0 ? math.pi + 0.55 : -0.55;
      _leaf(canvas, p, angle + sway * 3, len);
    }

    if (budP > 0.01) {
      _head(canvas, head, stemMax, budP, openP, fullP, wilt, dead, dim, vivid, sway * 5, phase, soilTop, cx);
    }
  }

  void _leaf(Canvas canvas, Offset at, double angle, double len) {
    final wd = len * 0.42;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(len * 0.5, -wd, len, 0)
      ..quadraticBezierTo(len * 0.5, wd * 0.9, 0, 0)
      ..close();
    canvas.drawPath(path, Paint()..shader = _lin(Offset.zero, Offset(len, 0), const [kLeafBaseColor, kLeafTipColor]));
    canvas.drawLine(
      Offset.zero,
      Offset(len * 0.92, 0),
      Paint()
        ..color = _a(kLeafVeinColor, 0.40)
        ..strokeWidth = 1,
    );
    canvas.restore();
  }

  // ---------------------------------------------------------------- flor

  /// Color de un pétalo: apagado por la falta de constancia, o intenso con la flor plena y sana.
  Color _tone(Color c, double dim, double vivid) {
    final hsl = HSLColor.fromColor(c);
    var s = hsl.saturation, l = hsl.lightness;
    if (dim > 0) {
      s *= (1 - dim);
      l *= (1 - dim * 0.22);
    }
    if (vivid > 0) {
      s = s * (1 + 0.30 * vivid);
      l = l * (1 - 0.04 * vivid);
    }
    return hsl.withSaturation(clamp01(s)).withLightness(clamp01(l)).toColor();
  }

  void _head(Canvas canvas, Offset c, double stemMax, double budP, double openP, double fullP, double wilt, double dead,
      double dim, double vivid, double tilt, double phase, double soilTop, double cx) {
    final petalMax = math.min(stemMax * 0.34, 74.0);
    final budR = petalMax * 0.30 * (0.25 + 0.75 * budP);
    final cols = [for (final k in _cols) _tone(k, dim, vivid)];
    final alive = 1 - dead;

    // Resplandor suave de la flor sana.
    final glowK = openP * (1 - wilt) * (1 - dim) * alive;
    if (glowK > 0.02) {
      final gc = cols[(cols.length / 2).floor()];
      canvas.drawCircle(c, petalMax * 2.0, Paint()..shader = _rad(c, petalMax * 2.0, [_a(gc, 0.26 * glowK), _a(gc, 0)]));
    }

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);

    // Sépalos (verde constante).
    final sepalK = 1 - smoothstep(0.55, 0.95, openP);
    final sepalShown = math.max(sepalK, dead);
    if (sepalShown > 0.02) {
      final sp = Paint()..color = _a(kSepalColor, sepalShown);
      for (var i = -1; i <= 1; i++) {
        canvas.save();
        canvas.rotate(math.pi / 2 + i * 0.55);
        final l = (dead > 0.5 ? petalMax * 0.18 : budR) * 1.35;
        canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..quadraticBezierTo(l * 0.5, -l * 0.32, l, 0)
            ..quadraticBezierTo(l * 0.5, l * 0.32, 0, 0),
          sp,
        );
        canvas.restore();
      }
    }

    // Capullo cerrado (se funde con los pétalos al abrirse).
    final budA = (1 - smoothstep(0.02, 0.28, openP)) * alive;
    if (budA > 0.01) {
      final bud = Rect.fromCenter(center: Offset(0, -budR * 0.45), width: budR * 1.5, height: budR * 2.3);
      final top = _tint(cols.last, 0.10), mid = cols.first;
      canvas.drawOval(bud, Paint()..shader = _lin(bud.topCenter, bud.bottomCenter, [_a(top, budA), _a(mid, budA), _a(_shade(mid, 0.28), budA)], const [0.0, 0.5, 1.0]));
    }

    if (openP > 0.01) {
      final fallenCount = (wilt * 8).floor();
      final gone = dead > 0.5;
      _ring(canvas, 8, math.pi / 8, petalMax * 1.0, openP, wilt, gone ? 8 : fallenCount, gone, cols, 0, phase, vivid);
      _ring(canvas, 8, 0, petalMax * 0.9, openP, wilt, gone ? 8 : fallenCount, gone, cols, 1, phase, vivid);
      if (fullP > 0.02) {
        _ring(canvas, 6, math.pi / 6, petalMax * 0.55, openP * fullP, wilt, gone ? 6 : math.min(6, fallenCount), gone, cols, 2, phase, vivid);
      }
      // Centro dorado (se seca si la flor muere).
      final cr = petalMax * (0.17 + 0.03 * dead) * openP;
      final centerCol = _lerp(kFlowerCenterColor, const Color(0xFF6E5D3E), dead);
      canvas.drawCircle(Offset.zero, cr, Paint()..shader = _rad(Offset.zero, cr, [_tint(centerCol, 0.18), centerCol, _shade(centerCol, 0.18)], const [0.0, 0.6, 1.0]));
      final dot = Paint()..color = _a(const Color(0xFF6B4A12), 0.55);
      for (var i = 0; i < 9; i++) {
        final a = i * 2.399963; // ángulo áureo
        final r = cr * 0.8 * math.sqrt((i + 1) / 9);
        canvas.drawCircle(Offset(math.cos(a) * r, math.sin(a) * r), cr * 0.07, dot);
      }
    }
    canvas.restore();

    // Destellos alrededor de la flor plena y sana.
    final sparkle = calm ? 0.0 : smoothstep(0.85, 1.0, 1 - dim * 1.4) * smoothstep(0.7, 1.0, openP) * (1 - wilt);
    if (sparkle > 0.02) _sparkles(canvas, c, petalMax, sparkle, cols, phase);

    // Pétalos caídos sobre la tierra (con el color de la flor, apagado).
    final fallen = dead > 0.5 ? 14 : (wilt * 8).floor();
    for (var i = 0; i < fallen; i++) {
      canvas.save();
      canvas.translate(cx + ((i % 2 == 0) ? -1 : 1) * (26.0 + i * 12.0), soilTop + 7 + (i % 3) * 4);
      canvas.rotate(0.6 * (i.isEven ? 1 : -1) + i * 0.4);
      final l = petalMax * 0.30;
      canvas.drawPath(_petalPath(l, l * 0.5), Paint()..color = _a(_shade(cols[i % cols.length], 0.10), 0.88));
      canvas.restore();
    }
  }

  void _sparkles(Canvas canvas, Offset c, double petalMax, double k, List<Color> cols, double phase) {
    final base = _tint(cols[(cols.length / 2).floor()], 0.55);
    for (final s in _glints) {
      final ang = s.a + phase * 0.25 * (s.d.floor().isEven ? 1 : -1);
      final r = petalMax * s.b;
      final pos = c + Offset(math.cos(ang) * r, math.sin(ang) * r * 0.9 - petalMax * 0.15);
      final tw = math.pow(0.5 + 0.5 * math.sin(phase * (2 + s.d) + s.c), 3).toDouble();
      final alpha = k * tw;
      if (alpha < 0.03) continue;
      final size = 2.0 + 4.5 * tw;
      canvas.drawCircle(pos, size * 2.2, Paint()..shader = _rad(pos, size * 2.2, [_a(base, 0.30 * alpha), _a(base, 0)]));
      final star = Path()
        ..moveTo(pos.dx, pos.dy - size)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx + size, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy + size)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx - size, pos.dy)
        ..quadraticBezierTo(pos.dx, pos.dy, pos.dx, pos.dy - size);
      canvas.drawPath(star, Paint()..color = _a(const Color(0xFFFFFFFF), 0.9 * alpha));
    }
  }

  /// Contorno de pétalo: el mismo para todas las flores (una especie).
  Path _petalPath(double len, double width) {
    final w = width;
    return Path()
      ..moveTo(0, 0)
      ..cubicTo(w * 0.50, -len * 0.10, w * 1.00, -len * 0.50, w * 0.60, -len * 0.86)
      ..cubicTo(w * 0.38, -len * 1.02, w * 0.10, -len * 1.02, 0, -len * 0.97)
      ..cubicTo(-w * 0.10, -len * 1.02, -w * 0.38, -len * 1.02, -w * 0.60, -len * 0.86)
      ..cubicTo(-w * 1.00, -len * 0.50, -w * 0.50, -len * 0.10, 0, 0)
      ..close();
  }

  /// Cuerpo del pétalo según el tipo de degradado de la identidad.
  ui.Shader _petalShader(int i, int n, double dirFromTop, double len, double reach, List<Color> cols, int layer) {
    final mid = identity.midStop;
    final to = Offset(0, -len);
    Color adj(Color c) => layer == 0 ? _shade(c, 0.12) : (layer == 2 ? _tint(c, 0.10) : c);
    final cc = [for (final c in cols) adj(c)];
    List<double> stops2() => cc.length == 2 ? const [0.0, 1.0] : [0.0, mid, 1.0];
    ui.Shader tonal(Color pc, [Color? tip]) => _lin(Offset.zero, to, [_shade(pc, 0.14), pc, tip ?? _tint(pc, 0.07)], const [0.0, 0.55, 1.0]);

    if (cc.length == 1) return tonal(cc.first); // identidad de un solo color
    switch (identity.kind) {
      case PetalGradient.solid:
        return tonal(cc.first);
      case PetalGradient.baseTip:
        return _lin(Offset.zero, to, cc, stops2());
      case PetalGradient.radial:
        return _rad(Offset.zero, reach, cc, stops2());
      case PetalGradient.lengthwise:
        {
          final t = (1 - math.cos(dirFromTop)) / 2; // 0 arriba, 1 abajo, continuo en todo el círculo
          return tonal(_multiLerp(cc, t));
        }
      case PetalGradient.edge:
        {
          final inner = cc.length >= 3 ? cc[1] : _lerp(cc.first, cc[1], 0.25);
          return _lin(Offset.zero, to, [cc.first, inner], const [0.0, 1.0]);
        }
      case PetalGradient.progressive:
        {
          final x = i / n;
          final Color pc;
          if (cc.length == 2) {
            pc = _lerp(cc[0], cc[1], 1 - (2 * x - 1).abs()); // onda triangular: sin saltos al cerrar el círculo
          } else {
            final s = (x * 3).floor() % 3;
            pc = _lerp(cc[s], cc[(s + 1) % 3], x * 3 - (x * 3).floor());
          }
          return tonal(pc);
        }
      case PetalGradient.alternating:
        {
          final pc = cc[i % cc.length];
          return tonal(pc, _lerp(pc, cc[(i + 1) % cc.length], 0.30));
        }
    }
  }

  void _ring(Canvas canvas, int n, double offset, double maxLen, double open, double wilt, int fallen, bool gone,
      List<Color> cols, int layer, double phase, double vivid) {
    final len = maxLen * (0.30 + 0.70 * open) * (1 - wilt * 0.30);
    final width = len * ui.lerpDouble(0.34, 0.58, open)!;
    final visible = gone ? 0 : n - math.min(fallen, n - 1); // los que caen desaparecen de la flor
    final edgeCol = cols.last;
    for (var i = 0; i < visible; i++) {
      final a = offset + i * (math.pi * 2 / n); // dirección del pétalo
      // Marchitamiento: el pétalo se arquea hacia abajo (solo los pétalos).
      final diff = ((math.pi / 2 - a + math.pi) % (math.pi * 2)) - math.pi;
      final droop = a + diff * wilt * 0.45;
      final breathe = calm ? 0.0 : math.sin(phase * 3 + i * 0.8 + layer) * 0.02;
      canvas.save();
      canvas.rotate(droop - math.pi / 2 + breathe);
      final p = _petalPath(len, width);
      canvas.drawPath(p, Paint()..shader = _petalShader(i, n, (a + math.pi / 2) % (math.pi * 2), len, maxLen, cols, layer));
      // Sombra de la base, nervios y brillo: igual en todas las flores.
      canvas.drawPath(p, Paint()..shader = _lin(Offset.zero, Offset(0, -len), [_a(const Color(0xFF000000), 0.26), _a(const Color(0xFF000000), 0)], const [0.0, 0.5]));
      final vein = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = _a(const Color(0xFF000000), 0.08);
      for (final dx in const [-0.28, 0.0, 0.28]) {
        canvas.drawPath(
          Path()
            ..moveTo(0, -len * 0.06)
            ..quadraticBezierTo(width * dx * 0.9, -len * 0.5, width * dx * 1.2, -len * 0.84),
          vein,
        );
      }
      if (identity.kind == PetalGradient.edge) {
        canvas.save();
        canvas.clipPath(p);
        canvas.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = len * 0.13
            ..color = _a(edgeCol, 0.80),
        );
        canvas.restore();
      }
      // Ligero brillo satinado en la punta (solo con la flor plena y sana).
      if (vivid > 0.02) {
        canvas.drawPath(p, Paint()..shader = _lin(Offset(0, -len * 0.45), Offset(0, -len), [_a(const Color(0xFFFFFFFF), 0), _a(const Color(0xFFFFFFFF), 0.20 * vivid)]));
      }
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _a(const Color(0xFFFFFFFF), 0.12 + 0.10 * vivid),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant FlowerPainter old) =>
      old.growth != growth ||
      old.wilt != wilt ||
      old.dead != dead ||
      old.vitality != vitality ||
      old.plant != plant ||
      old.identity.key != identity.key ||
      old.calm != calm ||
      old.hourOverride != hourOverride ||
      old.riseMin != riseMin ||
      old.setMin != setMin ||
      old.tick != tick ||
      old.time != time;
}
