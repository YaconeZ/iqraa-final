import 'package:adhan/adhan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/hijri_service.dart';
import 'package:iqra/core/location_provider.dart';
import 'package:iqra/core/prayer_service.dart';
import 'package:iqra/core/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('GeoPoint y HijriService tienen igualdad por valor (evita reconstrucciones)', () {
    expect(const GeoPoint(1, 2, 'a'), const GeoPoint(1, 2, 'a'));
    expect(const HijriService(HijriMethod.civil, 1), const HijriService(HijriMethod.civil, 1));
    expect(const HijriService(HijriMethod.civil, 1) == const HijriService(HijriMethod.civil, 0), false);
  });

  test('Horarios: se cachean por clave y salen ordenados', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    final key = PrayerKey(const GeoPoint(40.4168, -3.7038), DateTime(2026, 12, 6));
    final sub = c.listen(scheduleProvider(key), (_, __) {});
    final a = c.read(scheduleProvider(key));
    final b = c.read(scheduleProvider(PrayerKey(const GeoPoint(40.4168, -3.7038), DateTime(2026, 12, 6))));
    expect(identical(a, b), true);
    final t = a.today;
    final order = [Prayer.fajr, Prayer.dhuhr, Prayer.asr, Prayer.maghrib, Prayer.isha];
    for (var i = 0; i < order.length - 1; i++) {
      expect(t[order[i]]!.isBefore(t[order[i + 1]]!), true);
    }
    sub.close();
  });
}
