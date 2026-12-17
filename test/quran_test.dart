import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/settings_provider.dart';
import 'package:iqra/features/quran/data/mp3quran_api.dart';
import 'package:iqra/features/quran/data/quran_prefs.dart';
import 'package:iqra/features/quran/domain/mushaf.dart';
import 'package:iqra/features/quran/domain/quran_mode.dart';
import 'package:iqra/features/quran/domain/recitation.dart';
import 'package:iqra/features/quran/domain/riwaya.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json(Riwaya r) =>
    jsonDecode(File(r.asset).readAsStringSync()) as Map<String, dynamic>;

Future<ProviderContainer> _container([Map<String, Object> initial = const {}]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('Mushaf (texto de los .docx del Complejo del Rey Fahd)', () {
    test('Hafs: 604 páginas, 114 suras y 6236 aleyas', () {
      final m = MushafData.fromJson(Riwaya.hafs, _json(Riwaya.hafs));
      expect(m.pages.length, 604);
      expect(m.surahs.length, 114);
      expect(m.surah(2).ayahCount, 286);
      expect(m.surah(114).ayahCount, 6);
    });

    test('Warsh: 604 páginas, 114 suras y 6214 aleyas (numera distinto que Hafs)', () {
      final m = MushafData.fromJson(Riwaya.warsh, _json(Riwaya.warsh));
      expect(m.pages.length, 604);
      expect(m.surah(2).ayahCount, 285);
    });

    test('Warsh: la nun final usa la forma con punto de la fuente', () {
      final w = MushafData.fromJson(Riwaya.warsh, _json(Riwaya.warsh));
      final text = [
        for (final page in w.pages)
          for (final line in page.lines)
            if (line is BasmalaLine) line.text
            else if (line is TextLine) line.text,
      ].join(' ');
      expect(text, contains('\u{FEE6}'));
      expect(text, isNot(contains(RegExp(r'ن[\u064B-\u065F\u0670\u06D6-\u06ED]*(?=\s|$)'))));

      final h = MushafData.fromJson(Riwaya.hafs, _json(Riwaya.hafs));
      final hafsText = [
        for (final page in h.pages)
          for (final line in page.lines)
            if (line is BasmalaLine) line.text
            else if (line is TextLine) line.text,
      ].join(' ');
      expect(hafsText, isNot(contains('\u{FEE6}')));
    });

    test('15 líneas por página (8 en las dos primeras)', () {
      for (final r in Riwaya.values) {
        final m = MushafData.fromJson(r, _json(r));
        expect(m.pages[0].lines.length, 8);
        expect(m.pages[1].lines.length, 8);
        expect(m.pages.skip(2).every((p) => p.lines.length == 15), isTrue);
      }
    });

    test('Navegación: cada aleya se localiza en su página', () {
      final h = MushafData.fromJson(Riwaya.hafs, _json(Riwaya.hafs));
      expect(h.pageOf(1, 1), 1);
      expect(h.pageOf(2, 1), 2);
      expect(h.pageOf(114, 6), 604);
      expect(h.pageOf(2, 287), isNull);
      expect(h.suraOnPage(1), 1);
      expect(h.surah(2).page, 2);
      expect(h.firstAyahOnPage(1), const AyahRef(1, 1));
    });

    test('La basmala va aparte salvo en la sura 9 (y en la 1 de Hafs, donde es la aleya 1)', () {
      bool hasBasmala(MushafData m, int sura) {
        for (final p in m.pages) {
          for (var i = 0; i < p.lines.length - 1; i++) {
            final l = p.lines[i];
            if (l is HeaderLine && l.sura == sura) return p.lines[i + 1] is BasmalaLine;
          }
        }
        return false;
      }

      final h = MushafData.fromJson(Riwaya.hafs, _json(Riwaya.hafs));
      final w = MushafData.fromJson(Riwaya.warsh, _json(Riwaya.warsh));
      expect(hasBasmala(h, 1), isFalse);
      expect(hasBasmala(h, 2), isTrue);
      expect(hasBasmala(w, 1), isTrue);
    });

    test('Un JSON de otra recitación se rechaza: no se mezclan Hafs y Warsh', () {
      expect(() => MushafData.fromJson(Riwaya.hafs, _json(Riwaya.warsh)), throwsFormatException);
      expect(() => MushafData.fromJson(Riwaya.warsh, _json(Riwaya.hafs)), throwsFormatException);
    });

    test('Los créditos del Complejo del Rey Fahd se conservan', () {
      for (final r in Riwaya.values) {
        expect(_json(r)['credits'] as String, contains('مجمع الملك فهد'));
      }
    });

    test('Dígitos árabe-índicos', () {
      expect(toArabicDigits(32), '٣٢');
      expect(toArabicDigits(604), '٦٠٤');
    });

    test('Hay 114 nombres de sura', () {
      final names = jsonDecode(File('assets/quran/surah_names.json').readAsStringSync()) as List<dynamic>;
      expect(names.length, 114);
    });
  });

  group('Recitación elegida', () {
    test('Primera vez: no hay recitación y hay que elegir', () async {
      final c = await _container();
      expect(c.read(quranRiwayaProvider), isNull);
    });

    test('Elegir una la guarda, y al reabrir la app se mantiene', () async {
      final c = await _container();
      await c.read(quranRiwayaProvider.notifier).select(Riwaya.warsh);
      expect(c.read(quranRiwayaProvider), Riwaya.warsh);
      expect(c.read(prefsProvider).getString(QuranRiwayaNotifier.prefKey), 'warsh');

      final prefs = c.read(prefsProvider);
      final reopened = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
      addTearDown(reopened.dispose);
      expect(reopened.read(quranRiwayaProvider), Riwaya.warsh);
    });

    test('Cambiarla desde Ajustes actualiza el estado y lo guardado', () async {
      final c = await _container({QuranRiwayaNotifier.prefKey: 'hafs'});
      expect(c.read(quranRiwayaProvider), Riwaya.hafs);
      await c.read(quranRiwayaProvider.notifier).select(Riwaya.warsh);
      expect(c.read(quranRiwayaProvider), Riwaya.warsh);
      expect(c.read(prefsProvider).getString(QuranRiwayaNotifier.prefKey), 'warsh');
    });

    test('Un valor guardado desconocido se trata como «sin elegir»', () async {
      final c = await _container({QuranRiwayaNotifier.prefKey: 'otra'});
      expect(c.read(quranRiwayaProvider), isNull);
    });

    test('Borrar datos vuelve a pedir la recitación', () async {
      final c = await _container({QuranRiwayaNotifier.prefKey: 'hafs'});
      expect(c.read(quranRiwayaProvider), Riwaya.hafs);
      await c.read(settingsProvider.notifier).resetAll();
      c.invalidate(quranRiwayaProvider);
      expect(c.read(quranRiwayaProvider), isNull);
    });

    test('El recitador elegido se guarda por separado para cada riwaya', () async {
      final c = await _container();
      await c.read(selectedMoshafProvider(Riwaya.hafs).notifier).select(11);
      await c.read(selectedMoshafProvider(Riwaya.warsh).notifier).select(22);
      expect(c.read(selectedMoshafProvider(Riwaya.hafs)), 11);
      expect(c.read(selectedMoshafProvider(Riwaya.warsh)), 22);
    });
  });

  group('MP3Quran: nunca mezclar Hafs y Warsh', () {
    test('El nombre de la recitación decide a qué riwaya pertenece', () {
      expect(Riwaya.hafs.matchesApiName('حفص عن عاصم - مرتل'), isTrue);
      expect(Riwaya.warsh.matchesApiName('ورش عن نافع من طريق الأزرق'), isTrue);
      expect(Riwaya.hafs.matchesApiName('ورش عن نافع'), isFalse);
      expect(Riwaya.warsh.matchesApiName('حفص عن عاصم'), isFalse);
      expect(Riwaya.hafs.matchesApiName('قالون عن نافع'), isFalse);
      expect(Riwaya.warsh.matchesApiName('المصحف المعلم'), isFalse);
    });

    test('parseReciters descarta recitaciones de otra riwaya aunque el servidor las devuelva', () {
      final json = {
        'reciters': [
          {
            'id': 7,
            'name': 'قارئ',
            'moshaf': [
              {'id': 1, 'name': 'حفص عن عاصم - مرتل', 'server': 'https://s1.example/a/', 'surah_list': '1,2,3,'},
              {'id': 2, 'name': 'ورش عن نافع', 'server': 'https://s1.example/b/', 'surah_list': '1,2'},
              {'id': 3, 'name': 'المصحف المعلم', 'server': 'https://s1.example/c/', 'surah_list': '1'},
              {'id': 4, 'name': 'حفص عن عاصم', 'server': 'https://s1.example/d/', 'surah_list': ''},
            ],
          },
        ],
      };
      final hafs = parseReciters(json, Riwaya.hafs);
      expect(hafs.map((r) => r.moshafId), [1]);
      expect(hafs.single.suras, {1, 2, 3});
      expect(parseReciters(json, Riwaya.warsh).map((r) => r.moshafId), [2]);
    });

    test('La URL del audio es servidor + sura con tres cifras + .mp3', () {
      final r = parseReciters({
        'reciters': [
          {
            'id': 1,
            'name': 'x',
            'moshaf': [
              {'id': 9, 'name': 'حفص عن عاصم', 'server': 'http://srv.example/dir', 'surah_list': '1,114'},
            ],
          },
        ],
      }, Riwaya.hafs).single;
      expect(r.audioUri(1).toString(), 'https://srv.example/dir/001.mp3');
      expect(r.audioUri(114).toString(), 'https://srv.example/dir/114.mp3');
    });

    test('Las carpetas de audio y de tiempos se comparan sin esquema ni barra final', () {
      expect(normalizeServer('https://server6.mp3quran.net/akdr/'), normalizeServer('http://Server6.mp3quran.net/akdr'));
    });

    test('Recitation se guarda y se recupera de la caché', () {
      final r = parseReciters({
        'reciters': [
          {
            'id': 3,
            'name': 'ن',
            'moshaf': [
              {'id': 5, 'name': 'ورش عن نافع', 'server': 'https://a.example/w/', 'surah_list': '1,2'},
            ],
          },
        ],
      }, Riwaya.warsh).single.copyWith(timingReadId: 77);
      final back = Recitation.fromJson(jsonDecode(jsonEncode(r.toJson())) as Map<String, dynamic>)!;
      expect(back.riwaya, Riwaya.warsh);
      expect(back.timingReadId, 77);
      expect(back.suras, {1, 2});
    });
  });

  group('Sincronización: solo con tiempos fiables', () {
    List<dynamic> api(List<List<int>> rows) => [
          for (final r in rows) {'ayah': r[0], 'start_time': r[1], 'end_time': r[2]},
        ];

    test('Aleya 0 = introducción; la aleya que suena se halla por tiempo', () {
      final p = AyahTimings.parse(api([[0, 0, 4000], [1, 4000, 9000], [2, 9000, 15000], [3, 15000, 20000]]),
          sura: 2, expectedAyahs: 3);
      final t = p.timings!;
      expect(t.ayahAt(1000), isNull); // introducción
      expect(t.ayahAt(4000), 1);
      expect(t.ayahAt(14999), 2);
      expect(t.ayahAt(99999), 3);
      expect(t.spanOf(2)!.startMs, 9000);
    });

    test('Si el recitador cuenta distinto que el texto no hay resaltado', () {
      final p = AyahTimings.parse(api([[1, 0, 1000], [2, 1000, 2000]]), sura: 1, expectedAyahs: 7);
      expect(p.timings, isNull);
      expect(p.problem, isNotNull);
    });

    test('Tiempos desordenados o rotos no se usan', () {
      final p = AyahTimings.parse(api([[1, 5000, 6000], [2, 1000, 2000]]), sura: 1, expectedAyahs: 2);
      expect(p.timings, isNull);
    });
  });

  test('Modos: la ruta desconocida cae en Visual', () {
    expect(QuranMode.fromPath('audio'), QuranMode.audio);
    expect(QuranMode.fromPath('audiovisual'), QuranMode.audiovisual);
    expect(QuranMode.fromPath('nada'), QuranMode.visual);
  });
}
