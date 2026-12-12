import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/habits/habit_models.dart';
import 'package:iqra/features/flower/flower_engine.dart';

/// Puntuación interna de la flor. Los valores esperados salen de simular el mismo algoritmo
/// aparte (ver README); aquí se comprueban las propiedades que importan.
void main() {
  DayLog day(DateTime d, {int on = 0, int late = 0, int pages = 0}) {
    final prayers = <int, PrayerRecord>{};
    for (var i = 0; i < on + late; i++) {
      prayers[i] = PrayerRecord(
        prayer: i,
        scheduledAtMs: 0,
        status: i < on ? PrayerStatus.onTime : PrayerStatus.lateConfirmed,
      );
    }
    return DayLog(dateKey(d), prayers: prayers, pages: {for (var p = 0; p < pages; p++) 'hafs:$p'});
  }

  final start = DateTime(2026, 1, 1);

  /// Cierra [n] días con el patrón dado y devuelve el estado.
  FlowerState run(FlowerState s, int from, List<DayLog Function(DateTime)> pattern) {
    final logs = <String, DayLog>{};
    var d = addDays(start, from);
    for (final f in pattern) {
      logs[dateKey(d)] = f(d);
      d = addDays(d, 1);
    }
    return settle(s, d, (k) => logs[k] ?? DayLog(k));
  }

  List<DayLog Function(DateTime)> repeat(int n, DayLog Function(DateTime) f) => List.filled(n, f);
  DayLog Function(DateTime) typical = (d) => day(d, on: 5);
  DayLog Function(DateTime) perfect = (d) => day(d, on: 5, pages: 2);
  DayLog Function(DateTime) idle = (d) => day(d);

  test('valor del día: 5 puntuales + lectura = 1; sin respuestas = 0; «todavía no» no resta', () {
    expect(dayScore(day(start, on: 5, pages: 2)), closeTo(1.0, 1e-9));
    expect(dayScore(day(start, on: 5)), closeTo(0.7, 1e-9));
    expect(dayScore(day(start)), 0);
    expect(dayScore(day(start, late: 5)), lessThan(dayScore(day(start, on: 5))));
  });

  test('leer muchísimas páginas en un día no pasa de su tope', () {
    expect(dayScore(day(start, pages: 60)), closeTo(0.3, 1e-9));
  });

  test('la constancia hace crecer la flor hasta florecer', () {
    final s = run(FlowerState.fresh(start), 0, repeat(40, typical));
    expect(stageOf(s.growth, s.vitality), FlowerStage.bloom);
    expect(s.vitality, closeTo(1.0, 1e-6));
  });

  test('un solo día malo no cambia bruscamente la flor', () {
    final good = run(FlowerState.fresh(start), 0, repeat(20, typical));
    final withBad = run(FlowerState.fresh(start), 0, [...repeat(20, typical), idle]);
    expect(withBad.vitality, closeTo(good.vitality, 0.01));
    expect(good.growth - withBad.growth, lessThan(1.0));
  });

  test('un día de lectura masiva no compensa semanas de abandono', () {
    final s = run(FlowerState.fresh(start), 0, [...repeat(20, idle), (d) => day(d, pages: 60)]);
    expect(stageOf(s.growth, s.vitality), FlowerStage.seed);
    expect(s.growth, lessThan(2));
  });

  test('el abandono prolongado marchita la flor, pero nunca la devuelve a semilla', () {
    final bloomed = run(FlowerState.fresh(start), 0, repeat(30, perfect));
    expect(stageOf(bloomed.growth, bloomed.vitality), FlowerStage.bloom);
    final neglected = run(FlowerState.fresh(start), 0, [...repeat(30, perfect), ...repeat(60, idle)]);
    expect(stageOf(neglected.growth, neglected.vitality), FlowerStage.wilting);
    expect(neglected.growth, greaterThanOrEqualTo(kFlowerConfig.sproutAt));
    expect(wiltFactor(neglected.growth, neglected.vitality), greaterThan(0.5));
  });

  test('la recuperación siempre es posible', () {
    final recovered = run(FlowerState.fresh(start), 0, [...repeat(30, perfect), ...repeat(60, idle), ...repeat(15, typical)]);
    expect(stageOf(recovered.growth, recovered.vitality), isNot(FlowerStage.wilting));
    expect(recovered.vitality, closeTo(1.0, 0.05));
  });

  test('hoy solo suma: un día a medias no penaliza la vista', () {
    final settled = run(FlowerState.fresh(start), 0, repeat(10, typical));
    final today = DateTime(2026, 1, 11);
    final before = viewOf(settled, DayLog(dateKey(today)));
    expect(before.growth, closeTo(settled.growth, 1e-9));
    final after = viewOf(settled, day(today, on: 2));
    expect(after.growth, greaterThan(before.growth));
    expect(after.vitality, greaterThanOrEqualTo(before.vitality));
  });

  test('el estado se guarda y se recupera igual', () {
    final s = run(FlowerState.fresh(start), 0, repeat(25, typical));
    final back = FlowerState.fromJson(s.toJson());
    expect(back.growth, s.growth);
    expect(back.vitality, s.vitality);
    expect(back.lastDay, s.lastDay);
    expect(back.history.length, s.history.length);
    expect(s.history, isNotEmpty); // el historial de evolución registra los cambios de etapa
  });

  test('settle no reprocesa días ya cerrados', () {
    final s = run(FlowerState.fresh(start), 0, repeat(5, typical));
    final again = settle(s, DateTime(2026, 1, 6), (k) => DayLog(k));
    expect(identical(again, s), isTrue);
  });
}
