/// Motor de la flor. Dart puro (sin Flutter): se prueba con `flutter test`.
///
/// CRECIMIENTO = TIEMPO: desde que se planta la semilla, la flor crece sola y rápido (48 h hasta la
/// flor plena; a las ~3 h ya sale el tallo). Los HÁBITOS (oraciones y lectura) no aceleran ni frenan
/// ese crecimiento: una vez crecida, deciden su VITALIDAD (colores vivos, marchitarse, morir y volver).
///
/// Principios (ver README):
/// - Es una herramienta de seguimiento PERSONAL; no mide la fe ni la aceptación de las obras.
/// - Premia la constancia: el crecimiento y la vitalidad avanzan día a día con límites,
///   así que un único día (bueno o malo) no cambia bruscamente el estado.
/// - La lectura de un día está acotada (`pagesForFullReading`): leer 60 páginas de golpe
///   no compensa semanas de abandono.
/// - Una oración sin confirmar no cuenta como abandonada: simplemente no suma.
/// - Siempre hay recuperación: nada es irreversible.
library;

import 'dart:math' as math;
import '../../core/habits/habit_models.dart';

/// Todos los pesos y umbrales en un único sitio.
class FlowerConfig {
  /// Horas desde que se planta la semilla hasta la flor plena (crecimiento por tiempo).
  final double growthHours;

  /// Los primeros días los hábitos aún no afectan a la vitalidad: la flor está creciendo.
  final int graceDays;

  /// Valor de cada oración confirmada (1 = puntual, menos si fue tras la puntualidad).
  final double weightOnTime;
  final double weightLate;

  /// Reparto del valor de un día entre oraciones y lectura (suman 1).
  final double prayerShare;
  final double readingShare;

  /// Páginas/día que llenan la parte de lectura (más páginas no suman más ese día).
  final double pagesForFullReading;

  /// Lo que resta un día cada oración que el usuario DECLARÓ «todavía no» y no confirmó después
  /// (proporcional: 5 de 5 resta `missPenalty`). Sin responder no resta nada.
  final double missPenalty;

  /// Vitalidad: media móvil exponencial de los valores diarios.
  final double ewmaHalfLifeDays;
  final double healthyLevel; // media a partir de la cual la vitalidad es máxima
  final double maxVitalityDrop; // máxima bajada por día
  final double maxVitalityRise; // máxima subida por día (recuperarse es más rápido que caer)
  final double initialEwma;

  /// Umbrales de crecimiento (0-100) de cada etapa.
  final double sproutAt;
  final double budAt;
  final double openingAt;
  final double bloomAt;

  /// Por debajo de esta vitalidad (con la planta ya brotada) se muestra «marchitándose».
  final double wiltBelowVitality;

  /// Por debajo de esta vitalidad la flor «muere» (se caen todos los pétalos). Se recupera
  /// con constancia: oraciones a tiempo y lectura.
  final double deadBelowVitality;

  const FlowerConfig({
    this.growthHours = 48.0,
    this.graceDays = 2,
    this.weightOnTime = 1.0,
    this.weightLate = 0.55,
    this.prayerShare = 0.65,
    this.readingShare = 0.35,
    this.pagesForFullReading = 2.0,
    this.missPenalty = 0.30,
    this.ewmaHalfLifeDays = 5.0,
    this.healthyLevel = 0.8,
    this.maxVitalityDrop = 0.05,
    this.maxVitalityRise = 0.10,
    this.initialEwma = 0.8,
    this.sproutAt = 6.0,
    this.budAt = 22.0,
    this.openingAt = 45.0,
    this.bloomAt = 75.0,
    this.wiltBelowVitality = 0.38,
    this.deadBelowVitality = 0.08,
  });

  double get alpha => 1 - math.pow(0.5, 1 / ewmaHalfLifeDays).toDouble();

  /// Crecimiento (0-100) tras [elapsedMs] desde que se plantó la semilla.
  double growthAt(int elapsedMs) {
    if (elapsedMs <= 0) return 0;
    final g = elapsedMs / 3600000.0 / growthHours * 100;
    return g > 100 ? 100 : g;
  }
}

const FlowerConfig kFlowerConfig = FlowerConfig();

enum FlowerStage { seed, sprout, bud, opening, bloom, wilting, dead }

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

/// smoothstep; admite bordes en orden descendente (edge0 > edge1).
double smoothstep(double edge0, double edge1, double x) {
  final t = clamp01((x - edge0) / (edge1 - edge0));
  return t * t * (3 - 2 * t);
}

/// Valor de un día: de 0 a 1 (puede bajar hasta `-missPenalty` si el usuario declaró «todavía no»
/// y no lo confirmó después). Con [misses] en false solo cuenta lo positivo (la vista de HOY).
double dayScore(DayLog d, [FlowerConfig c = kFlowerConfig, bool misses = true]) {
  var p = 0.0;
  for (final r in d.prayers.values) {
    if (r.status == PrayerStatus.onTime) {
      p += c.weightOnTime;
    } else if (r.status == PrayerStatus.lateConfirmed) {
      p += c.weightLate;
    } // notYet y sin confirmar: no suman
  }
  final prayer = clamp01(p / 5);
  final reading = clamp01(d.pagesRead / c.pagesForFullReading);
  var s = c.prayerShare * prayer + c.readingShare * reading;
  if (misses) s -= c.missPenalty * (d.count(PrayerStatus.notYet) / 5);
  return s < -c.missPenalty ? -c.missPenalty : (s > 1 ? 1 : s);
}

FlowerStage stageOf(double growth, double vitality, [FlowerConfig c = kFlowerConfig]) {
  if (growth < c.sproutAt) return FlowerStage.seed;
  if (vitality < c.deadBelowVitality) return FlowerStage.dead;
  if (vitality < c.wiltBelowVitality) return FlowerStage.wilting;
  if (growth < c.budAt) return FlowerStage.sprout;
  if (growth < c.openingAt) return FlowerStage.bud;
  if (growth < c.bloomAt) return FlowerStage.opening;
  return FlowerStage.bloom;
}

/// 0 = sana, 1 = muy marchita. Solo aplica cuando la planta ya brotó.
double wiltFactor(double growth, double vitality, [FlowerConfig c = kFlowerConfig]) {
  if (growth < c.sproutAt) return 0;
  return smoothstep(c.wiltBelowVitality + 0.05, 0.15, vitality);
}

/// 0 = viva, 1 = muerta (sin pétalos). Solo aplica cuando la planta ya brotó.
double deadFactor(double growth, double vitality, [FlowerConfig c = kFlowerConfig]) {
  if (growth < c.sproutAt) return 0;
  return smoothstep(c.deadBelowVitality + 0.06, c.deadBelowVitality - 0.04, vitality);
}

class FlowerState {
  final int plantedMs; // instante en que se plantó la semilla (de él depende el crecimiento)
  final double vitality; // 0-1
  final double ewma; // media móvil de valores diarios
  final String startDay; // primer día contado
  final String lastDay; // último día cerrado ya procesado
  final List<Map<String, dynamic>> history; // cambios de etapa: {d, s, g}

  const FlowerState({
    required this.plantedMs,
    required this.vitality,
    required this.ewma,
    required this.startDay,
    required this.lastDay,
    this.history = const [],
  });

  /// Estado inicial: una semilla sana plantada en [plantedMs]. Los [FlowerConfig.graceDays] primeros
  /// días no cuentan para la vitalidad.
  factory FlowerState.fresh(DateTime first, {required int plantedMs, FlowerConfig c = kFlowerConfig}) => FlowerState(
        plantedMs: plantedMs,
        vitality: 1,
        ewma: c.initialEwma,
        startDay: dateKey(first),
        lastDay: dateKey(addDays(first, c.graceDays - 1)),
      );

  double growthAt(int nowMs, [FlowerConfig c = kFlowerConfig]) => c.growthAt(nowMs - plantedMs);

  FlowerState copyWith({
    int? plantedMs,
    double? vitality,
    double? ewma,
    String? lastDay,
    List<Map<String, dynamic>>? history,
  }) =>
      FlowerState(
        plantedMs: plantedMs ?? this.plantedMs,
        vitality: vitality ?? this.vitality,
        ewma: ewma ?? this.ewma,
        startDay: startDay,
        lastDay: lastDay ?? this.lastDay,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'p': plantedMs,
        'v': vitality,
        'e': ewma,
        'start': startDay,
        'last': lastDay,
        'h': history,
      };

  /// Los estados guardados por versiones anteriores no tienen `p`: se replantan en [fallbackPlantedMs].
  factory FlowerState.fromJson(Map<String, dynamic> j, {int fallbackPlantedMs = 0}) => FlowerState(
        plantedMs: (j['p'] as num?)?.toInt() ?? fallbackPlantedMs,
        vitality: (j['v'] as num).toDouble(),
        ewma: (j['e'] as num).toDouble(),
        startDay: j['start'] as String,
        lastDay: j['last'] as String,
        history: [for (final h in (j['h'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)],
      );
}

/// Cierra un día: aplica su valor a la vitalidad (el crecimiento no depende de los hábitos).
FlowerState applyDay(FlowerState s, DayLog d, {FlowerConfig c = kFlowerConfig}) {
  final score = dayScore(d, c);
  final e = s.ewma + c.alpha * (score - s.ewma);
  final target = clamp01(e / c.healthyLevel);
  final dv = (target - s.vitality).clamp(-c.maxVitalityDrop, c.maxVitalityRise).toDouble();
  final v = clamp01(s.vitality + dv);

  var history = s.history;
  final start = parseDateKey(d.dateKey).millisecondsSinceEpoch;
  final end = addDays(parseDateKey(d.dateKey), 1).millisecondsSinceEpoch;
  final before = stageOf(s.growthAt(start, c), s.vitality, c);
  final gEnd = s.growthAt(end, c);
  final after = stageOf(gEnd, v, c);
  if (before != after) {
    history = [
      ...history,
      {'d': d.dateKey, 's': after.index, 'g': (gEnd * 10).round() / 10},
    ];
    if (history.length > 120) history = history.sublist(history.length - 120);
  }
  return s.copyWith(vitality: v, ewma: e, history: history);
}

/// Procesa todos los días cerrados (hasta ayer) que faltan. Devuelve la misma instancia
/// si no había nada que procesar.
FlowerState settle(
  FlowerState s,
  DateTime today,
  DayLog Function(String day) load, {
  FlowerConfig c = kFlowerConfig,
}) {
  final todayKey = dateKey(today);
  final yesterdayKey = dateKey(addDays(today, -1));
  if (yesterdayKey.compareTo(s.lastDay) <= 0) return s; // al día (o reloj retrasado)
  var cur = s;
  var day = addDays(parseDateKey(s.lastDay), 1);
  final earliest = addDays(today, -400); // tope: tras un año sin abrir, el resultado ya saturó
  if (day.isBefore(earliest)) day = earliest;
  while (dateKey(day).compareTo(todayKey) < 0) {
    cur = applyDay(cur, load(dateKey(day)), c: c);
    day = addDays(day, 1);
  }
  return cur.copyWith(lastDay: yesterdayKey);
}

/// Lo que se dibuja ahora: crecimiento por tiempo + vitalidad cerrada (y lo que lleva hoy, que solo suma).
class FlowerView {
  final double growth;
  final double vitality;
  final FlowerStage stage;
  final double wilt;
  final double dead; // 0 viva … 1 muerta
  final double todayScore;
  final List<Map<String, dynamic>> history;
  const FlowerView({
    required this.growth,
    required this.vitality,
    required this.stage,
    required this.wilt,
    required this.dead,
    required this.todayScore,
    this.history = const [],
  });
}

FlowerView viewOf(FlowerState settled, DayLog today, int nowMs, [FlowerConfig c = kFlowerConfig]) {
  final g = settled.growthAt(nowMs, c);
  final score = dayScore(today, c, false); // hoy solo suma
  final e = settled.ewma + c.alpha * math.max(0.0, score - settled.ewma);
  final target = clamp01(e / c.healthyLevel);
  final v = target > settled.vitality
      ? clamp01(settled.vitality + math.min(c.maxVitalityRise, target - settled.vitality))
      : settled.vitality;
  return FlowerView(
    growth: g,
    vitality: v,
    stage: stageOf(g, v, c),
    wilt: wiltFactor(g, v, c),
    dead: deadFactor(g, v, c),
    todayScore: score,
    history: settled.history,
  );
}
