import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/habits/habit_models.dart';

/// Seguimiento de oraciones: qué se registra con cada respuesta y qué NO se afirma.
void main() {
  const at = 1000000000000; // hora de la oración (ms)
  int min(int m) => at + m * 60000;
  PrayerRecord ans(PrayerRecord? prev, bool yes, int nowMs) =>
      PrayerRecord.apply(prev, prayer: 0, scheduledAtMs: at, yes: yes, nowMs: nowMs, via: 'notification');

  test('«Sí» dentro del margen es puntual y guarda la hora de confirmación', () {
    final r = ans(null, true, min(12));
    expect(r.status, PrayerStatus.onTime);
    expect(r.confirmedAtMs, min(12));
    expect(r.events.single.yes, isTrue);
  });

  test('«Sí» fuera del margen de puntualidad es una confirmación posterior', () {
    final r = ans(null, true, min(61));
    expect(r.status, PrayerStatus.lateConfirmed);
    expect(r.confirmedAtMs, min(61));
  });

  test('«Todavía no» no da puntualidad y permite confirmar después (como posterior)', () {
    final pending = ans(null, false, min(10));
    expect(pending.status, PrayerStatus.notYet);
    expect(pending.confirmedAtMs, isNull);
    // Aunque confirme dentro del margen, tras un «Todavía no» no se otorga la puntualidad.
    final later = ans(pending, true, min(30));
    expect(later.status, PrayerStatus.lateConfirmed);
    expect(later.events.length, 2);
  });

  test('una oración confirmada no se degrada ni se reconfirma', () {
    final done = ans(null, true, min(5));
    final again = ans(done, false, min(20));
    expect(again.status, PrayerStatus.onTime);
    expect(again.confirmedAtMs, min(5));
  });

  test('la misma acción entregada dos veces no duplica el registro', () {
    final once = ans(null, true, min(5));
    final twice = ans(once, true, min(5));
    expect(twice.events.length, 1);
  });

  test('sin respuesta el estado es «sin confirmar», nunca «no rezó»', () {
    final day = const DayLog('2026-12-12');
    expect(day.statusOf(2), PrayerStatus.unconfirmed);
    expect(day.hasActivity, isFalse);
  });

  test('el registro de un día se guarda y se recupera igual', () {
    final r = ans(ans(null, false, min(10)), true, min(40));
    final day = DayLog('2026-12-12', prayers: {0: r}, pages: {'hafs:5', 'warsh:12'});
    final back = DayLog.fromJson(day.toJson());
    expect(back.statusOf(0), PrayerStatus.lateConfirmed);
    expect(back.prayers[0]!.events.length, 2);
    expect(back.pagesRead, 2);
  });

  test('las fechas se manejan por día de calendario', () {
    expect(dateKey(DateTime(2026, 3, 8)), '2026-03-08');
    expect(addDays(DateTime(2026, 3, 31), 1), DateTime(2026, 4, 1));
    expect(parseDateKey('2026-12-12'), DateTime(2026, 12, 12));
  });
}
