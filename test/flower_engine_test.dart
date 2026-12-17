import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/habits/habit_models.dart';
import 'package:iqra/features/flower/flower_engine.dart';

typedef DayFn = DayLog Function(DateTime);

/// Motor de la flor: el CRECIMIENTO depende del tiempo (48 h hasta la flor plena) y los HÁBITOS solo
/// mueven la vitalidad. Los valores esperados salen de tool/sim/flower_sim.py.
void main() {
  DayLog day(DateTime d, {int on = 0, int late = 0, int notYet = 0, int pages = 0}) {
    final prayers = <int, PrayerRecord>{};
    for (var i = 0; i < on + late + notYet; i++) {
      prayers[i] = PrayerRecord(
        prayer: i,
        scheduledAtMs: 0,
        status: i < on
            ? PrayerStatus.onTime
            : (i < on + late ? PrayerStatus.lateConfirmed : PrayerStatus.notYet),
      );
    }
    return DayLog(dateKey(d), prayers: prayers, pages: {for (var p = 0; p < pages; p++) 'hafs:$p'});
  }

  const hour = 3600000;
  final start = DateTime(2026, 1, 1);
  final plantedMs = start.millisecondsSinceEpoch;

  /// Cierra los días del patrón (empezando en [from]) y devuelve el estado.
  FlowerState run(FlowerState s, int from, List<DayFn> pattern) {
    final logs = <String, DayLog>{};
    var d = addDays(start, from);
    for (final f in pattern) {
      logs[dateKey(d)] = f(d);
      d = addDays(d, 1);
    }
    return settle(s, d, (k) => logs[k] ?? DayLog(k));
  }

  FlowerState fresh() => FlowerState.fresh(start, plantedMs: plantedMs);
  List<DayFn> rep(int n, DayFn f) => List.filled(n, f);
  DayFn perfect = (d) => day(d, on: 5, pages: 2);
  DayFn ontime = (d) => day(d, on: 5);
  DayFn idle = (d) => day(d);
  DayFn allNo = (d) => day(d, notYet: 5);
  DayFn lateOnly = (d) => day(d, late: 5);

  double g(int hours) => kFlowerConfig.growthAt(hours * hour);
  FlowerStage st(FlowerState s) => stageOf(100, s.vitality); // flor ya crecida: solo importa la vitalidad

  test('valor del día: puntuales + lectura = 1; sin responder = 0; «todavía no» resta', () {
    expect(dayScore(day(start, on: 5, pages: 2)), closeTo(1.0, 1e-9));
    expect(dayScore(day(start, on: 5)), closeTo(0.65, 1e-9));
    expect(dayScore(day(start)), 0);
    expect(dayScore(day(start, late: 5)), closeTo(0.65 * 0.55, 1e-9));
    expect(dayScore(day(start, notYet: 5)), closeTo(-0.30, 1e-9));
    expect(dayScore(day(start, notYet: 5), kFlowerConfig, false), 0); // hoy no penaliza
  });

  test('leer muchísimas páginas en un día no pasa de su tope', () {
    expect(dayScore(day(start, pages: 60)), closeTo(0.35, 1e-9));
  });

  test('el crecimiento es por tiempo: a las 5 h ya hay tallo y a las 48 h la flor está plena', () {
    expect(g(0), 0);
    expect(g(5), closeTo(10.42, 0.05));
    expect(g(24), closeTo(50, 1e-9));
    expect(g(48), closeTo(100, 1e-9));
    expect(g(100), 100); // no pasa de 100
    expect(kFlowerConfig.growthAt(-5 * hour), 0); // reloj atrasado: no hay crecimiento negativo
    expect(stageOf(g(0), 1.0), FlowerStage.seed);
    expect(stageOf(g(3), 1.0), FlowerStage.sprout); // sale el tallo
    expect(stageOf(g(5), 1.0), FlowerStage.sprout);
    expect(stageOf(g(12), 1.0), FlowerStage.bud);
    expect(stageOf(g(24), 1.0), FlowerStage.opening);
    expect(stageOf(g(36), 1.0), FlowerStage.bloom);
    expect(stageOf(g(48), 1.0), FlowerStage.bloom);
  });

  test('recién plantada es una semilla, y a las 5 horas ya brota; los hábitos no cambian el crecimiento', () {
    final empty = DayLog(dateKey(start));
    expect(viewOf(fresh(), empty, plantedMs).stage, FlowerStage.seed);
    final at5 = viewOf(fresh(), empty, plantedMs + 5 * hour);
    expect(at5.stage, FlowerStage.sprout);
    expect(at5.growth, closeTo(10.42, 0.05));
    final withHabits = viewOf(fresh(), day(start, on: 5, pages: 2), plantedMs + 5 * hour);
    expect(withHabits.growth, at5.growth);
  });

  test('en los dos primeros días los hábitos aún no afectan a la vitalidad', () {
    final s = run(fresh(), 0, rep(2, allNo));
    expect(s.vitality, 1.0);
    final five = run(fresh(), 0, rep(5, allNo)); // 3 días ya contados
    expect(five.vitality, inInclusiveRange(0.8, 0.9));
  });

  test('con constancia la flor mantiene la vitalidad al máximo (colores vivos)', () {
    final s = run(fresh(), 0, rep(21, perfect));
    expect(st(s), FlowerStage.bloom);
    expect(s.vitality, closeTo(1.0, 0.02));
  });

  test('rezar a tiempo pero sin leer el Mushaf la deja viva pero más apagada', () {
    final s = run(fresh(), 0, rep(45, ontime));
    expect(st(s), FlowerStage.bloom);
    expect(s.vitality, inInclusiveRange(0.75, 0.88));
  });

  test('confirmar siempre tarde la apaga bastante, sin marchitarla del todo', () {
    final s = run(fresh(), 0, rep(60, lateOnly));
    expect(s.vitality, inInclusiveRange(0.35, 0.55));
    expect(st(s), isNot(FlowerStage.dead));
  });

  test('un solo día malo no cambia bruscamente la flor', () {
    final good = run(fresh(), 0, rep(20, perfect));
    final withBad = run(fresh(), 0, [...rep(20, perfect), idle]);
    expect(withBad.vitality, closeTo(good.vitality, 0.01));
  });

  test('un día de lectura masiva no compensa semanas de abandono', () {
    final pages = run(fresh(), 0, [...rep(20, idle), (d) => day(d, pages: 60)]);
    final silent = run(fresh(), 0, [...rep(20, idle), idle]);
    expect(pages.vitality - silent.vitality, lessThan(0.08));
  });

  test('sin actividad se marchita poco a poco y acaba muriendo', () {
    final w = run(fresh(), 0, [...rep(30, perfect), ...rep(15, idle)]);
    expect(st(w), FlowerStage.wilting);
    expect(wiltFactor(100, w.vitality), greaterThan(0.3));
    final dead = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle)]);
    expect(st(dead), FlowerStage.dead);
    expect(deadFactor(100, dead.vitality), greaterThan(0.9));
    expect(dead.history, isNotEmpty); // el historial de evolución registra marchitarse y morir
  });

  test('responder «todavía no» y no confirmar la lleva igualmente a morir (y baja más la media)', () {
    final no = run(fresh(), 0, [...rep(30, perfect), ...rep(20, allNo)]);
    final silent = run(fresh(), 0, [...rep(30, perfect), ...rep(20, idle)]);
    expect(st(no), FlowerStage.dead);
    expect(no.ewma, lessThan(silent.ewma - 0.2));
  });

  test('una flor muerta solo vuelve con constancia: rezar a tiempo y leer', () {
    final deadState = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle)]);
    expect(st(deadState), FlowerStage.dead);
    final three = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle), ...rep(3, ontime)]);
    expect(three.vitality, greaterThan(0.2)); // ya mejora…
    expect(st(three), isNot(FlowerStage.dead)); // …pero aún no está bien
    final eight = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle), ...rep(8, perfect)]);
    expect(st(eight), FlowerStage.bloom);
    expect(eight.vitality, greaterThan(0.7));
  });

  test('hoy solo suma: un día a medias no penaliza la vista', () {
    final settled = run(fresh(), 0, rep(10, ontime));
    final today = DateTime(2026, 1, 11);
    final now = plantedMs + 10 * 24 * hour;
    final before = viewOf(settled, DayLog(dateKey(today)), now);
    final after = viewOf(settled, day(today, on: 2, notYet: 3), now);
    expect(after.vitality, greaterThanOrEqualTo(before.vitality)); // el «todavía no» de hoy aún no resta
    expect(after.growth, before.growth); // el crecimiento solo depende del tiempo
  });

  test('el estado se guarda y se recupera igual, con su historial', () {
    final s = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle)]);
    final back = FlowerState.fromJson(s.toJson());
    expect(back.plantedMs, s.plantedMs);
    expect(back.vitality, s.vitality);
    expect(back.lastDay, s.lastDay);
    expect(back.history.length, s.history.length);
  });

  test('un estado guardado por una versión anterior (sin hora de plantación) se replanta', () {
    final old = {'g': 50.0, 'v': 0.9, 'e': 0.7, 'start': '2026-01-01', 'last': '2026-01-05', 'h': <dynamic>[]};
    final s = FlowerState.fromJson(old, fallbackPlantedMs: 123456);
    expect(s.plantedMs, 123456);
    expect(s.vitality, 0.9);
  });

  test('settle no reprocesa días ya cerrados', () {
    final s = run(fresh(), 0, rep(5, ontime));
    final again = settle(s, DateTime(2026, 1, 6), (k) => DayLog(k));
    expect(identical(again, s), isTrue);
  });
}
