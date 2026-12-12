import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/features/flower/flower_identity.dart';

void main() {
  test('la paleta tiene los 24 colores y sus ids no se repiten', () {
    expect(kFlowerPalette.length, 24);
    expect(kFlowerPalette.map((c) => c.id).toSet().length, 24);
    expect(paletteColor('rosa').argb, 0xFFE88BAA);
    expect(paletteColor('dorado').argb, 0xFFD4AD45);
  });

  test('el filtro de armonía admite mezclas naturales y descarta las chocantes', () {
    expect(pairIsHarmonious('rosa', 'magenta'), isTrue);
    expect(pairIsHarmonious('blanco', 'azul'), isTrue);
    expect(pairIsHarmonious('violeta', 'amarillo'), isTrue); // como un pensamiento
    expect(pairIsHarmonious('rojo', 'turquesa'), isFalse); // complementarios
    expect(pairIsHarmonious('azul', 'naranja'), isFalse);
    expect(pairIsHarmonious('esmeralda', 'rubi'), isFalse);
    expect(pairIsHarmonious('rosa', 'rosa'), isFalse);
  });

  test('no todas las combinaciones posibles están permitidas', () {
    expect(kHarmoniousPairs.length, lessThan(276));
    expect(kHarmoniousTriples.length, lessThan(2024));
    expect(kHarmoniousPairs.length, greaterThan(50));
    expect(kHarmoniousTriples.length, greaterThan(100));
    for (final p in kHarmoniousPairs) {
      expect(isHarmonious(p), isTrue);
    }
  });

  test('todo lo que genera el generador es armonioso y bien formado', () {
    final rnd = Random(7);
    for (var i = 0; i < 800; i++) {
      final id = randomIdentity(rnd);
      expect(isHarmonious(id.colorIds), isTrue, reason: id.key);
      expect(id.colors.length, id.colorIds.length);
      for (final c in id.colors) {
        expect(c >> 24, 0xFF);
      }
      if (id.colorIds.length == 1) expect(id.kind, PetalGradient.solid);
      if (id.colorIds.length > 1) expect(id.kind, isNot(PetalGradient.solid));
    }
  });

  test('la clave y el id son estables y sobreviven al guardado', () {
    final id = randomIdentity(Random(3));
    final back = FlowerIdentity.fromJson(id.toJson());
    expect(back.key, id.key);
    expect(back.id, id.id);
    expect(id.id, startsWith('fi_'));
    expect(back.colors, id.colors);
  });

  test('se detectan las identidades repetidas y se descartan', () async {
    // Se reservan de antemano las primeras 300 identidades que saldrían con esta semilla…
    final taken = <String, String>{};
    final probe = Random(42);
    for (var i = 0; i < 300; i++) {
      taken[randomIdentity(probe).key] = 'otro-usuario';
    }
    final registry = InMemoryIdentityRegistry(taken);
    // …y se crea una con la MISMA secuencia: tiene que saltarse todas las ocupadas.
    final mine = await createUniqueIdentity(Random(42), registry, 'yo');
    expect(taken.containsKey(mine.key), isFalse);
    expect(registry.owners[mine.key], 'yo');
  });

  test('reservar dos veces la misma clave para otro propietario falla', () async {
    final r = InMemoryIdentityRegistry();
    expect(await r.reserve('k', 'a'), isTrue);
    expect(await r.reserve('k', 'b'), isFalse);
    expect(await r.reserve('k', 'a'), isTrue); // el mismo propietario sí
  });

  test('varias flores creadas seguidas no se repiten entre sí', () async {
    final r = InMemoryIdentityRegistry();
    final rnd = Random(9);
    final keys = <String>{};
    for (var i = 0; i < 300; i++) {
      keys.add((await createUniqueIdentity(rnd, r, 'u$i')).key);
    }
    expect(keys.length, 300);
  });

  test('las variaciones controladas no salen del rango natural', () {
    final c = FlowerIdentity(
      colorIds: const ['rosa', 'magenta'],
      kind: PetalGradient.baseTip,
      saturationStep: 2,
      lightnessStep: -2,
    ).colors;
    expect(c.length, 2);
    final plain = const FlowerIdentity(colorIds: ['rosa', 'magenta'], kind: PetalGradient.baseTip).colors;
    expect(deltaE(c[0], plain[0]), lessThan(15)); // un matiz, no otro color
  });
}
