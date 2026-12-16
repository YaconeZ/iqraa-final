import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/habits/habit_models.dart';
import 'package:iqra/features/flower/flower_engine.dart';

typedef DayFn = DayLog Function(DateTime);

/// Puntuación interna de la flor. Los valores esperados salen de simular el mismo algoritmo
/// aparte (tool/sim/flower_sim.py); aquí se comprueban las propiedades que importan.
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

  final start = DateTime(2026, 1, 1);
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

  FlowerState fresh() => FlowerState.fresh(start);
  List<DayFn> rep(int n, DayFn f) => List.filled(n, f);
  DayFn perfect = (d) => day(d, on: 5, pages: 2);
  DayFn ontime = (d) => day(d, on: 5);
  DayFn idle = (d) => day(d);
  DayFn allNo = (d) => day(d, notYet: 5);
  DayFn lateOnly = (d) => day(d, late: 5);

  FlowerStage st(FlowerState s) => stageOf(s.growth, s.vitality);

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

  test('el primer día es una semilla, incluso con todo hecho', () {
    final today = viewOf(fresh(), day(start, on: 5, pages: 2));
    expect(today.stage, FlowerStage.seed);
    expect(viewOf(fresh(), DayLog(dateKey(start))).stage, FlowerStage.seed);
  });

  test('con constancia perfecta crece día a día hasta florecer, con la vitalidad al máximo', () {
    final three = run(fresh(), 0, rep(3, perfect));
    expect(st(three), FlowerStage.sprout);
    final s = run(fresh(), 0, rep(21, perfect));
    expect(st(s), FlowerStage.bloom);
    expect(s.growth, greaterThan(99));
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
    expect(good.growth - withBad.growth, lessThan(1.0));
  });

  test('un día de lectura masiva no compensa semanas de abandono', () {
    final s = run(fresh(), 0, [...rep(20, idle), (d) => day(d, pages: 60)]);
    expect(st(s), FlowerStage.seed);
    expect(s.growth, lessThan(2));
  });

  test('sin actividad se marchita poco a poco y acaba muriendo', () {
    final w = run(fresh(), 0, [...rep(30, perfect), ...rep(15, idle)]);
    expect(st(w), FlowerStage.wilting);
    expect(wiltFactor(w.growth, w.vitality), greaterThan(0.3));
    final dead = run(fresh(), 0, [...rep(30, perfect), ...rep(40, idle)]);
    expect(st(dead), FlowerStage.dead);
    expect(deadFactor(dead.growth, dead.vitality), greaterThan(0.9));
    expect(dead.growth, greaterThanOrEqualTo(kFlowerConfig.sproutAt)); // nunca vuelve a semilla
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
    final before = viewOf(settled, DayLog(dateKey(today)));
    expect(before.growth, closeTo(settled.growth, 1e-9));
    final after = viewOf(settled, day(today, on: 2, notYet: 3));
    expect(after.growth, greaterThan(before.growth)); // el «todavía no» de hoy aún no resta
    expect(after.vitality, greaterThanOrEqualTo(before.vitality));
  });

  test('el estado se guarda y se recupera igual, con su historial de evolución', () {
    final s = run(fresh(), 0, rep(25, perfect));
    final back = FlowerState.fromJson(s.toJson());
    expect(back.growth, s.growth);
    expect(back.vitality, s.vitality);
    expect(back.lastDay, s.lastDay);
    expect(back.history.length, s.history.length);
    expect(s.history, isNotEmpty);
  });

  test('settle no reprocesa días ya cerrados', () {
    final s = run(fresh(), 0, rep(5, ontime));
    final again = settle(s, DateTime(2026, 1, 6), (k) => DayLog(k));
    expect(identical(again, s), isTrue);
  });
}
