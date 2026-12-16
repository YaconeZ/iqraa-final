import 'package:adhan/adhan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'location_provider.dart';
import 'settings_provider.dart';

const prayerOrder = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];

/// Horarios locales de un día. Cálculo 100 % offline.
Map<Prayer, DateTime> prayerTimesFor(GeoPoint p, DateTime day, AppSettings s) {
  final params = s.method.getParameters();
  params.madhab = s.madhab;
  params.adjustments.fajr = s.adjust[0];
  params.adjustments.dhuhr = s.adjust[1];
  params.adjustments.asr = s.adjust[2];
  params.adjustments.maghrib = s.adjust[3];
  params.adjustments.isha = s.adjust[4];
  final pt = PrayerTimes(Coordinates(p.lat, p.lng), DateComponents.from(day), params);
  return {for (final pr in prayerOrder) pr: pt.timeForPrayer(pr)!.toLocal()};
}

/// Amanecer y atardecer del día en la ubicación (para el cielo de la flor).
({DateTime sunrise, DateTime sunset}) sunTimesFor(GeoPoint p, DateTime day, AppSettings s) {
  final params = s.method.getParameters();
  final pt = PrayerTimes(Coordinates(p.lat, p.lng), DateComponents.from(day), params);
  return (sunrise: pt.timeForPrayer(Prayer.sunrise)!.toLocal(), sunset: pt.timeForPrayer(Prayer.maghrib)!.toLocal());
}

class DaySchedule {
  final DateTime day;
  final Map<Prayer, DateTime> today, tomorrow, yesterday;
  const DaySchedule(this.day, this.yesterday, this.today, this.tomorrow);
}

class PrayerKey {
  final GeoPoint point;
  final DateTime day; // solo año-mes-día
  const PrayerKey(this.point, this.day);
  @override
  bool operator ==(Object o) => o is PrayerKey && o.point == point && o.day == day;
  @override
  int get hashCode => Object.hash(point, day);
}

/// Los horarios se calculan una vez por día/ubicación/ajustes (antes: 3 cálculos por segundo).
/// Solo se invalida si cambian los ajustes que afectan al cálculo.
final scheduleProvider = Provider.autoDispose.family<DaySchedule, PrayerKey>((ref, key) {
  ref.watch(settingsProvider.select((s) => (s.method, s.madhab, s.adjust.join(',')))); // invalidación
  final s = ref.read(settingsProvider);
  final d = key.day;
  return DaySchedule(
    d,
    prayerTimesFor(key.point, DateTime(d.year, d.month, d.day - 1, 12), s),
    prayerTimesFor(key.point, DateTime(d.year, d.month, d.day, 12), s),
    prayerTimesFor(key.point, DateTime(d.year, d.month, d.day + 1, 12), s),
  );
});
