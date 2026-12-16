import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/features/flower/sky.dart';

/// Cielo según la hora (amanecer 6:30 y atardecer 18:30 si no se conocen los reales).
void main() {
  test('de día es de día y de noche es de noche', () {
    expect(skyAt(12 * 60).day, closeTo(1.0, 1e-9));
    expect(skyAt(0).day, closeTo(0.0, 1e-9));
    expect(skyAt(3 * 60).day, closeTo(0.0, 1e-9));
    expect(skyAt(22 * 60).day, closeTo(0.0, 1e-9));
  });

  test('la transición es gradual y los tonos cálidos aparecen al amanecer y al atardecer', () {
    final rise = skyAt(390);
    expect(rise.day, inInclusiveRange(0.4, 0.6));
    expect(rise.twilight, greaterThan(0.9));
    final set = skyAt(1110);
    expect(set.twilight, greaterThan(0.9));
    expect(skyAt(12 * 60).twilight, lessThan(0.05));
    // Sin saltos: minuto a minuto el día cambia poco.
    for (var m = 300; m < 500; m++) {
      expect((skyAt(m + 1.0).day - skyAt(m.toDouble()).day).abs(), lessThan(0.06));
    }
  });

  test('el sol solo aparece de día y la luna recorre la noche', () {
    expect(skyAt(12 * 60).sunP, closeTo(0.458, 0.01));
    expect(skyAt(2 * 60).sunP, isNull);
    expect(skyAt(1110).moonP, closeTo(0.0, 0.01));
    expect(skyAt(390).moonP, closeTo(1.0, 0.01));
    expect(skyAt(0).moonP, inInclusiveRange(0.3, 0.6));
  });

  test('usa el amanecer y el atardecer reales cuando se conocen', () {
    // Invierno: sale a las 8:00 y se pone a las 17:00.
    final winterNoon = skyAt(12 * 60, riseMin: 480, setMin: 1020);
    expect(winterNoon.day, closeTo(1.0, 1e-9));
    expect(skyAt(7 * 60, riseMin: 480, setMin: 1020).day, closeTo(0.0, 1e-9));
    expect(skyAt(17.5 * 60, riseMin: 480, setMin: 1020).day, lessThan(0.5));
    // Datos absurdos: se vuelve a los valores por defecto.
    expect(skyAt(12 * 60, riseMin: 900, setMin: 600).day, closeTo(1.0, 1e-9));
  });
}
