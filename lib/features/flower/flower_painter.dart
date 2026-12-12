import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'flower_engine.dart' show smoothstep, clamp01;
import 'flower_identity.dart';

// ---------------------------------------------------------------------------------------
// CONSTANTES BOTÁNICAS — idénticas para todos los usuarios y en todos los estados.
// Ningún parámetro del painter (marchitamiento, vitalidad, identidad) las modifica: el tallo,
// las hojas, la tierra y el centro de la flor nunca cambian de color. Solo cambian los pétalos.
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

Color _a(Color c, double o) => c.withAlpha((clamp01(o) * 255).round());

Offset _bez(Offset p0, Offset p1, Offset p2, Offset p3, double t) {
  final u = 1 - t;
  return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t);
}

class _Speck {
  final double fx, fy, r, a;
  final int tone;
  const _Speck(this.fx, this.fy, this.r, this.a, this.tone);
}

final List<_Speck> _specks = () {
  final rnd = math.Random(11);
  return [
    for (var i = 0; i < 150; i++)
      _Speck(rnd.nextDouble(), rnd.nextDouble(), 0.7 + rnd.nextDouble() * 1.8, 0.18 + rnd.nextDouble() * 0.3, rnd.nextInt(3)),
  ];
}();

/// Interpola entre varios colores repartidos uniformemente (t de 0 a 1).
Color _multiLerp(List<Color> cols, double t) {
  if (cols.length == 1) return cols.first;
  final x = clamp01(t) * (cols.length - 1);
  final i = math.min(x.floor(), cols.length - 2);
  return Color.lerp(cols[i], cols[i + 1], x - i)!;
}

Color _shade(Color c, double k) => Color.lerp(c, const Color(0xFF000000), k)!;
Color _tint(Color c, double k) => Color.lerp(c, const Color(0xFFFFFFFF), k)!;

/// Escena de la flor: tierra y planta que crece de forma continua. Una sola especie.
///
/// - [growth] 0-100: planta joven → primer crecimiento → capullo → flor abierta → flor plena.
/// - [wilt] 0-1: los PÉTALOS pierden saturación, se arquean hacia abajo y caen (reversible).
/// - [vitality] 0-1: apagado suave del color de los pétalos.
/// - [plant] 0-1: la plántula emerge de la tierra (la primera vez).
/// - [time]: reloj ambiental (0-1 en bucle de 24 s) para el balanceo.
/// - [calm]: movimiento reducido (accesibilidad): sin balanceo ni respiración.
class FlowerPainter extends CustomPainter {
  final double growth, wilt, vitality, plant;
  final FlowerIdentity identity;
  final Animation<double> time;
  final bool calm;
  final List<Color> _cols;

  FlowerPainter({
    required this.growth,
    required this.wilt,
    required this.vitality,
    required this.plant,
    required this.identity,
    required this.time,
    this.calm = false,
  })  : _cols = [for (final c in identity.colors) Color(c)],
        super(repaint: time);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final phase = calm ? 0.0 : time.value * math.pi * 2; // bucle exacto de 24 s
    final soilTop = h * 0.76;
    final cx = w * 0.5;
    final g = clamp01(growth / 100);

    final sproutP = smoothstep(0.04, 0.30, g);
    // Desde la primera etapa ya asoma un pequeño capullo con el color propio de la flor.
    final budP = math.max(smoothstep(0.18, 0.45, g), 0.14 * Curves.easeOutCubic.transform(clamp01(plant)));
    final openP = smoothstep(0.42, 0.80, g);
    final fullP = smoothstep(0.72, 1.0, g);
    final w01 = clamp01(wilt);
    // Apagado de los pétalos: nunca llega a perder del todo el matiz (la identidad se conserva).
    final dim = clamp01(w01 * 0.5 + (1 - vitality) * 0.35).clamp(0.0, 0.6).toDouble();
    final emerge = Curves.easeOutCubic.transform(clamp01(plant));

    _background(canvas, size, soilTop, cx);
    _soil(canvas, size, soilTop, cx);
    if (emerge > 0.01) {
      _roots(canvas, soilTop, cx, sproutP, h, emerge);
      _plantShadow(canvas, soilTop, cx, sproutP, w, h, emerge);
      _plant(canvas, size, soilTop, cx, phase,
          sproutP: sproutP, budP: budP, openP: openP, fullP: fullP, wilt: w01, dim: dim, emerge: emerge);
    }
    _mound(canvas, soilTop, cx);
  }

  // ---------------------------------------------------------------- fondo / luz

  void _background(Canvas canvas, Size size, double soilTop, double cx) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, soilTop), const [Color(0xFF020306), Color(0xFF070B12), Color(0xFF0E1622)]),
    );
    // Luz suave y fría de fondo, detrás de la planta (iluminación natural, sin brillos).
    final c = Offset(cx - size.width * 0.06, soilTop - size.height * 0.30);
    final r = size.width * 0.8;
    canvas.drawCircle(c, r, Paint()..shader = ui.Gradient.radial(c, r, [_a(const Color(0xFFBFDDF4), 0.11), _a(const Color(0xFFBFDDF4), 0)]));
  }

  // ---------------------------------------------------------------- tierra

  double _surfaceY(double x, double soilTop, double cx, double moundH) {
    final d = (x - cx) / 38;
    return soilTop + math.sin(x * 0.031) * 2.6 + math.sin(x * 0.0117 + 1) * 2.0 - moundH * math.exp(-d * d);
  }

  void _soil(Canvas canvas, Size size, double soilTop, double cx) {
    final w = size.width, h = size.height;
    final moundH = 9.0 * smoothstep(0.0, 0.6, plant);
    final path = Path()..moveTo(0, h);
    path.lineTo(0, _surfaceY(0, soilTop, cx, moundH));
    for (double x = 6; x <= w + 6; x += 6) {
      path.lineTo(x, _surfaceY(x, soilTop, cx, moundH));
    }
    path.lineTo(w, h);
    path.close();
    canvas.drawPath(
      path,
      Paint()..shader = ui.Gradient.linear(Offset(0, soilTop - 10), Offset(0, h), const [kSoilTop, kSoilMid, kSoilDeep]),
    );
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
      canvas.drawCircle(Offset(s.fx * w, soilTop + s.fy * (h - soilTop)), s.r, Paint()..color = _a(tones[s.tone], s.a));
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

  void _mound(Canvas canvas, double soilTop, double cx) {
    // Tierra removida alrededor de la base de la plántula.
    final k = smoothstep(0.0, 0.5, plant);
    if (k <= 0) return;
    final p = Path()
      ..moveTo(cx - 24, soilTop + 8)
      ..quadraticBezierTo(cx - 11, soilTop - 2.5 * k, cx, soilTop - 3 * k)
      ..quadraticBezierTo(cx + 11, soilTop - 2.5 * k, cx + 24, soilTop + 8)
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

  void _roots(Canvas canvas, double soilTop, double cx, double sproutP, double h, double emerge) {
    final len = (h * 0.045 + h * 0.07 * sproutP) * emerge;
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

  void _plantShadow(Canvas canvas, double soilTop, double cx, double sproutP, double w, double h, double emerge) {
    final rx = (14 + 30 * sproutP) * emerge;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + rx * 0.25, soilTop + 3), width: rx * 2, height: rx * 0.34),
      Paint()
        ..color = _a(const Color(0xFF000000), 0.40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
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
    required double dim,
    required double emerge,
  }) {
    final w = size.width, h = size.height;
    final stemMax = math.min(h * 0.46, w * 1.05);
    // Etapa inicial: plántula pequeña pero ya visible (nunca una "imagen" distinta).
    final grow = 0.20 + 0.80 * sproutP;
    final stemH = stemMax * (0.04 + 0.96 * Curves.easeOut.transform(grow)) * emerge;
    final sway = (math.sin(phase * 3) * 0.6 + math.sin(phase * 5 + 1) * 0.4) * 0.035;

    final base = Offset(cx, soilTop + 2);
    final head = Offset(cx + sway * stemH * 0.9, soilTop - stemH);
    final c1 = Offset(cx - stemH * 0.06 + sway * stemH * 0.2, soilTop - stemH * 0.38);
    final c2 = Offset(head.dx - stemH * 0.04, head.dy + stemH * 0.30);

    final stemW = ui.lerpDouble(2.2, 6.5, grow)!;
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

    // Hojas: (posición en el tallo, lado, aparece en, tamaño). El primer par es la plántula.
    const leafSpecs = <(double, double, double, double)>[
      (0.16, -1.0, -0.6, 0.14),
      (0.16, 1.0, -0.6, 0.14),
      (0.30, -1.0, 0.10, 0.16),
      (0.42, 1.0, 0.30, 0.18),
      (0.56, -1.0, 0.52, 0.15),
      (0.68, 1.0, 0.72, 0.12),
    ];
    for (final s in leafSpecs) {
      final k = smoothstep(s.$3, s.$3 + 0.25, sproutP) * emerge;
      if (k <= 0.01) continue;
      final p = _bez(base, c1, c2, head, s.$1);
      final len = stemMax * s.$4 * k;
      final angle = s.$2 < 0 ? math.pi + 0.55 : -0.55; // izquierda / derecha, algo hacia arriba
      _leaf(canvas, p, angle + sway * 3, len);
    }

    if (budP > 0.01) {
      _head(canvas, head, stemMax, budP, openP, fullP, wilt, dim, sway * 5, phase, soilTop, cx);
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
    canvas.drawPath(path, Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(len, 0), const [kLeafBaseColor, kLeafTipColor]));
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

  /// Color de un pétalo, con el marchitamiento aplicado SOLO aquí.
  Color _wilted(Color c, double dim) {
    if (dim <= 0) return c;
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withSaturation(clamp01(hsl.saturation * (1 - dim)))
        .withLightness(clamp01(hsl.lightness * (1 - dim * 0.22)))
        .toColor();
  }

  void _head(Canvas canvas, Offset c, double stemMax, double budP, double openP, double fullP, double wilt, double dim,
      double tilt, double phase, double soilTop, double cx) {
    final petalMax = math.min(stemMax * 0.34, 74.0);
    final budR = petalMax * 0.30 * (0.25 + 0.75 * budP);
    final cols = [for (final k in _cols) _wilted(k, dim)];

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);

    // Sépalos (verde constante).
    final sepalK = 1 - smoothstep(0.55, 0.95, openP);
    if (sepalK > 0.02) {
      final sp = Paint()..color = _a(kSepalColor, sepalK);
      for (var i = -1; i <= 1; i++) {
        canvas.save();
        canvas.rotate(math.pi / 2 + i * 0.55);
        final l = budR * 1.35;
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

    // Capullo: asoma el color propio de la flor.
    final budA = 1 - smoothstep(0.02, 0.28, openP);
    if (budA > 0.01) {
      final bud = Rect.fromCenter(center: Offset(0, -budR * 0.45), width: budR * 1.5, height: budR * 2.3);
      final top = _tint(cols.last, 0.10), mid = cols.first;
      canvas.drawOval(
        bud,
        Paint()..shader = ui.Gradient.linear(bud.topCenter, bud.bottomCenter, [_a(top, budA), _a(mid, budA), _a(_shade(mid, 0.28), budA)], const [0.0, 0.5, 1.0]),
      );
    }

    if (openP > 0.01) {
      final fallenCount = (wilt * 8).floor();
      _ring(canvas, 8, math.pi / 8, petalMax * 1.0, openP, wilt, fallenCount, cols, 0, phase);
      _ring(canvas, 8, 0, petalMax * 0.9, openP, wilt, fallenCount, cols, 1, phase);
      if (fullP > 0.02) {
        _ring(canvas, 6, math.pi / 6, petalMax * 0.55, openP * fullP, wilt, math.min(6, fallenCount), cols, 2, phase);
      }
      // Centro: constante para todas las flores.
      final cr = petalMax * 0.17 * openP;
      canvas.drawCircle(Offset.zero, cr, Paint()..color = kFlowerCenterColor);
      final dot = Paint()..color = _a(const Color(0xFF6B4A12), 0.55);
      for (var i = 0; i < 9; i++) {
        final a = i * 2.399963; // ángulo áureo
        final r = cr * 0.8 * math.sqrt((i + 1) / 9);
        canvas.drawCircle(Offset(math.cos(a) * r, math.sin(a) * r), cr * 0.07, dot);
      }
    }
    canvas.restore();

    // Pétalos caídos sobre la tierra (con el color de la flor, apagado).
    final fallen = (wilt * 8).floor();
    for (var i = 0; i < fallen; i++) {
      canvas.save();
      canvas.translate(cx + ((i % 2 == 0) ? -1 : 1) * (22.0 + i * 11.0), soilTop + 7 + (i % 3) * 4);
      canvas.rotate(0.6 * (i.isEven ? 1 : -1) + i * 0.4);
      final l = petalMax * 0.30;
      final p = _petalPath(l, l * 0.5);
      canvas.drawPath(p, Paint()..color = _a(_shade(cols[i % cols.length], 0.10), 0.88));
      canvas.restore();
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
  Shader _petalShader(int i, int n, double dirFromTop, double len, double reach, List<Color> cols, int layer) {
    final mid = identity.midStop;
    final to = Offset(0, -len);
    Color adj(Color c) => layer == 0 ? _shade(c, 0.12) : (layer == 2 ? _tint(c, 0.10) : c);
    final cc = [for (final c in cols) adj(c)];
    List<double> stops2() => cc.length == 2 ? const [0.0, 1.0] : [0.0, mid, 1.0];
    Shader tonal(Color pc, [Color? tip]) =>
        ui.Gradient.linear(Offset.zero, to, [_shade(pc, 0.14), pc, tip ?? _tint(pc, 0.07)], const [0.0, 0.55, 1.0]);

    if (cc.length == 1) return tonal(cc.first); // identidad de un solo color
    switch (identity.kind) {
      case PetalGradient.solid:
        return tonal(cc.first);
      case PetalGradient.baseTip:
        return ui.Gradient.linear(Offset.zero, to, cc, stops2());
      case PetalGradient.radial:
        return ui.Gradient.radial(Offset.zero, reach, cc, stops2());
      case PetalGradient.lengthwise:
        {
        final t = (1 - math.cos(dirFromTop)) / 2; // 0 arriba, 1 abajo, continuo en todo el círculo
        return tonal(_multiLerp(cc, t));
        }
      case PetalGradient.edge:
        {
        final body = cc.first;
        final inner = cc.length >= 3 ? cc[1] : Color.lerp(cc.first, cc.length > 1 ? cc[1] : cc.first, 0.25)!;
        return ui.Gradient.linear(Offset.zero, to, [body, inner], const [0.0, 1.0]);
        }
      case PetalGradient.progressive:
        {
        final x = i / n;
        final Color pc;
        if (cc.length == 2) {
          pc = Color.lerp(cc[0], cc[1], 1 - (2 * x - 1).abs())!; // onda triangular: sin saltos al cerrar el círculo
        } else {
          final s = (x * 3).floor() % 3;
          pc = Color.lerp(cc[s], cc[(s + 1) % 3], x * 3 - (x * 3).floor())!;
        }
        return tonal(pc);
        }
      case PetalGradient.alternating:
        {
        final pc = cc[i % cc.length];
        return tonal(pc, Color.lerp(pc, cc[(i + 1) % cc.length], 0.30)!);
        }
    }
  }

  void _ring(Canvas canvas, int n, double offset, double maxLen, double open, double wilt, int fallen, List<Color> cols,
      int layer, double phase) {
    final len = maxLen * (0.30 + 0.70 * open) * (1 - wilt * 0.30);
    final width = len * ui.lerpDouble(0.34, 0.58, open)!;
    final visible = n - math.min(fallen, n - 1); // los que caen desaparecen de la flor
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
      // Sombra de la base, nervios y brillo de borde: igual en todas las flores.
      canvas.drawPath(
        p,
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, -len), [_a(const Color(0xFF000000), 0.26), _a(const Color(0xFF000000), 0)], const [0.0, 0.5]),
      );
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
      canvas.drawPath(
        p,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _a(const Color(0xFFFFFFFF), 0.12),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant FlowerPainter old) =>
      old.growth != growth ||
      old.wilt != wilt ||
      old.vitality != vitality ||
      old.plant != plant ||
      old.identity.key != identity.key ||
      old.calm != calm ||
      old.time != time;
}
