import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/features/adhan/muezzin_catalog.dart';
import 'package:iqra/features/adhan/setup_strings.dart';

/// Elección de archivos del repositorio por nombre (sin red) y textos del menú inicial.
void main() {
  Map<String, dynamic> f(String name, int size) =>
      {'type': 'file', 'name': name, 'download_url': 'https://raw.example/$name', 'size': size};

  final List<Map<String, dynamic>> listing = [
    f('Abdulbasit_Abdusamad_2_-_Egypt_(عبد_الباسط_عبد_الصمد_-_مصر).mp3', 200),
    f('Abdulbasit_Abdusamad_1_-_Egypt_(عبد_الباسط_عبد_الصمد_-_مصر).mp3', 100),
    f('Abdulbasit_Abdusamad_7_-_Fajr_Egypt_(عبد_الباسط_عبد_الصمد_-_فجر_مصر).mp3', 700),
    f('Abdulbasit_Abdusamad_6_-_Fajr_Egypt_(عبد_الباسط_عبد_الصمد_-_فجر_مصر).mp3', 600),
    f('Mishary_Rashid_Alafasy_1_-_Kuwait_(مشاري_راشد_العفاسي_-_الكويت).mp3', 300),
    f('Adhan_Fajr_Algeria_(أذان_الفجر_الجزائر).mp3', 50),
    {'type': 'dir', 'name': 'Abdulbasit_Abdusamad_dir', 'download_url': null},
    f('Abdulbasit_Abdusamad_9_-_Egypt_(عبد_الباسط_عبد_الصمد_-_مصر).txt', 1),
  ];

  test('elige el Adhan normal de menor número y el de Fajr de menor número', () {
    final c = selectAdhanFiles(listing, muezzinById('abdulbasit'));
    expect(c.regular!.name, startsWith('Abdulbasit_Abdusamad_1_'));
    expect(c.fajr!.name, startsWith('Abdulbasit_Abdusamad_6_'));
    expect(c.regular!.size, 100);
  });

  test('un muezzin sin versión de Fajr solo tiene la normal', () {
    final c = selectAdhanFiles(listing, muezzinById('alafasy'));
    expect(c.regular!.name, startsWith('Mishary_Rashid_Alafasy_1_'));
    expect(c.fajr, isNull);
  });

  test('no mezcla grabaciones de otros muezzines ni de lugares', () {
    final c = selectAdhanFiles(listing, muezzinById('hussary'));
    expect(c.regular, isNull);
    expect(c.fajr, isNull);
  });

  test('los cuatro muezzines están definidos con su nombre árabe', () {
    expect(kMuezzins.map((m) => m.id), ['alafasy', 'abdulbasit', 'hussary', 'minshawi']);
    for (final m in kMuezzins) {
      expect(m.nameAr.trim(), isNotEmpty);
      expect(m.fileKeys.length, 2);
    }
  });

  test('el menú inicial: idioma elegido (es/fr/en/ar); otros idiomas → inglés; el árabe solo si se elige', () {
    expect(SetupStrings.forCode('es').title.main, 'Elige tu Muezzin');
    expect(SetupStrings.forCode('fr').title.main, 'Choisissez votre muezzin');
    expect(SetupStrings.forCode('en').title.main, 'Choose your muezzin');
    expect(SetupStrings.forCode('zh').title.main, 'Choose your muezzin'); // chino → inglés
    final ar = SetupStrings.forCode('ar');
    expect(ar.title.main, ar.title.ar); // en árabe el texto es el árabe
    expect(ar.title.single, isTrue);
    for (final code in ['es', 'fr', 'en', 'zh']) {
      final s = SetupStrings.forCode(code);
      expect(s.title.single, isFalse); // en los demás idiomas NO se muestra el árabe
      expect(s.title.main, isNot(ar.title.main));
      expect(s.cta.main, isNot(ar.cta.main));
    }
  });
}
