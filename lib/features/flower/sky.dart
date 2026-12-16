/// Estado del cielo según la hora del dispositivo. Dart puro (se prueba sin Flutter).
library;

import 'dart:math' as math;
import 'flower_engine.dart' show smoothstep, clamp01;

class SkyState {
  /// 0 = noche cerrada … 1 = día pleno (transición suave de ~1 hora en el amanecer y el atardecer).
  final double day;

  /// 0 … 1: intensidad de los colores cálidos del amanecer y el atardecer.
  final double twilight;

  /// Recorrido del sol por el cielo (0 al amanecer … 1 al atardecer), o null si está bajo el horizonte.
  final double? sunP;

  /// Recorrido de la luna durante la noche (0 al ponerse el sol … 1 al amanecer).
  final double moonP;

  const SkyState(this.day, this.twilight, this.sunP, this.moonP);
}

double minutesOfDay(DateTime t) => t.hour * 60 + t.minute + t.second / 60;

/// [minutes]: minutos desde la medianoche. [riseMin]/[setMin]: amanecer y atardecer reales de la
/// ubicación (si no se conocen, 6:30 y 18:30).
SkyState skyAt(num minutes, {double? riseMin, double? setMin}) {
  final m = minutes.toDouble();
  var rise = riseMin ?? 390.0, set = setMin ?? 1110.0;
  if (!(rise < set) || rise < 0 || set > 1440) {
    rise = 390;
    set = 1110;
  }
  final up = smoothstep(rise - 35, rise + 35, m);
  final down = 1 - smoothstep(set - 35, set + 35, m);
  final day = clamp01(up * down);
  double bell(double t) {
    final x = (m - t) / 40;
    return math.exp(-x * x);
  }

  final twilight = math.max(bell(rise), bell(set));
  double? sunP;
  if (m >= rise - 25 && m <= set + 25) sunP = clamp01((m - rise) / (set - rise));
  final nightLen = 1440 - set + rise;
  final sinceSunset = m >= set ? m - set : m + 1440 - set;
  final moonP = clamp01(sinceSunset / nightLen);
  return SkyState(day, twilight, sunP, moonP);
}
