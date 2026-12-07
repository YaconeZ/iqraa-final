import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/hijri_service.dart';
import 'package:iqra/features/hijri_calendar/moon.dart';
import 'package:iqra/features/qibla/qibla_math.dart';

void main() {
  test('Qibla: al sur de la Kaaba el rumbo es norte, al norte es sur', () {
    expect(qiblaBearing(-10, kaabaLng), closeTo(0, 0.01));
    expect(qiblaBearing(40, kaabaLng), closeTo(180, 0.01));
  });

  test('Distancia: un grado de latitud ~111 km y desde la Kaaba 0', () {
    expect(distanceToKaabaKm(kaabaLat, kaabaLng), closeTo(0, 0.001));
    expect(distanceToKaabaKm(kaabaLat + 1, kaabaLng), closeTo(111.19, 0.5));
  });

  test('Hijri civil: ida y vuelta consistente', () {
    const s = HijriService(HijriMethod.civil, 0);
    for (var y = 1440; y <= 1450; y++) {
      for (var m = 1; m <= 12; m++) {
        final days = s.daysInMonth(y, m);
        expect(days == 29 || days == 30, true);
        for (final d in [1, days]) {
          final h = s.fromGregorian(s.toGregorian(y, m, d));
          expect((h.y, h.m, h.d), (y, m, d));
        }
      }
    }
  });

  test('Ajuste manual desplaza la fecha un día', () {
    const a = HijriService(HijriMethod.civil, 0);
    const b = HijriService(HijriMethod.civil, 1);
    final g = DateTime(2025, 3, 10);
    final ha = a.fromGregorian(g), hb = b.fromGregorian(g.add(const Duration(days: -1)));
    expect((ha.y, ha.m, ha.d), (hb.y, hb.m, hb.d));
  });

  test('Luna: nueva en la época de referencia y llena 14,77 días después', () {
    final ref = DateTime.utc(2000, 1, 6, 18, 14);
    expect(moonFor(ref).illumination, closeTo(0, 0.001));
    expect(moonFor(ref.add(const Duration(hours: 354))).illumination, greaterThan(0.99));
  });
}
