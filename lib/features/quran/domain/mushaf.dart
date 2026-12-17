import 'riwaya.dart';

/// Referencia a una aleya (sura:aleya) según la numeración de la recitación en uso.
class AyahRef {
  final int sura, ayah;
  const AyahRef(this.sura, this.ayah);

  @override
  bool operator ==(Object other) => other is AyahRef && other.sura == sura && other.ayah == ayah;

  @override
  int get hashCode => sura * 1000 + ayah;

  @override
  String toString() => '$sura:$ayah';
}

/// Tramo de una línea que pertenece a una aleya. El texto incluye el marcador ۝N si
/// la aleya termina en él; la aleya puede continuar en la línea o página siguiente.
class MushafSegment {
  final int ayah;
  final String text;
  const MushafSegment(this.ayah, this.text);
}

/// La fuente KFGQPC de Warsh necesita la forma de presentación explícita de nun
/// final para dibujar su punto. Con la forma Unicode normal (`ن`), el shaping
/// automático de Flutter deja algunas nunes finales sin punto.
String _warshFinalNun(String text) => text.replaceAllMapped(
      RegExp(r'ن([\u064B-\u065F\u0670\u06D6-\u06ED]*)(?=\s|$)'),
      (m) => '\u{FEE6}${m[1]}',
    );

sealed class MushafLine {
  const MushafLine();
}

/// Encabezado de sura (el título está en [MushafSurah.title]).
final class HeaderLine extends MushafLine {
  final int sura;
  const HeaderLine(this.sura);
}

/// Basmala sin numerar que abre la sura.
final class BasmalaLine extends MushafLine {
  final String text;
  const BasmalaLine(this.text);
}

final class TextLine extends MushafLine {
  final int sura;
  final List<MushafSegment> segments;
  const TextLine(this.sura, this.segments);

  String get text => segments.map((s) => s.text).join(' ');
}

class MushafSurah {
  static const _prefix = 'سُورَةُ ';
  final int id;

  /// Título con la ortografía de la fuente de la recitación («سُورَةُ …»).
  final String title;
  final int ayahCount;

  /// Página (1-604) donde empieza la sura.
  final int page;
  const MushafSurah(this.id, this.title, this.ayahCount, this.page);

  /// Nombre sin el «سُورَةُ »; solo se dibuja bien con la fuente KFGQPC de su recitación.
  String get name => title.startsWith(_prefix) ? title.substring(_prefix.length) : title;
}

class MushafPage {
  final int number;
  final List<MushafLine> lines;
  const MushafPage(this.number, this.lines);
}

/// Un Mushaf completo de 604 páginas, con las líneas y los saltos de página del documento
/// original del Complejo del Rey Fahd.
class MushafData {
  static const pageCount = 604;
  final Riwaya riwaya;
  final String credits;
  final List<MushafSurah> surahs;
  final List<MushafPage> pages;
  final Map<int, int> _firstPage;

  const MushafData._(this.riwaya, this.credits, this.surahs, this.pages, this._firstPage);

  MushafSurah surah(int id) => surahs[id - 1];

  /// Página donde empieza la aleya, o `null` si no existe en esta recitación.
  int? pageOf(int sura, int ayah) => _firstPage[sura * 1000 + ayah];

  bool hasAyah(int sura, int ayah) => _firstPage.containsKey(sura * 1000 + ayah);

  /// Sura que encabeza la página (la de su primera línea).
  int suraOnPage(int page) {
    for (final l in pages[page - 1].lines) {
      if (l is HeaderLine) return l.sura;
      if (l is TextLine) return l.sura;
    }
    return 1;
  }

  /// Primera aleya con texto en la página (puede venir empezada de la página anterior).
  AyahRef? firstAyahOnPage(int page) {
    for (final l in pages[page - 1].lines) {
      if (l is TextLine && l.segments.isNotEmpty) return AyahRef(l.sura, l.segments.first.ayah);
    }
    return null;
  }

  /// Lee el JSON generado por tool/build_quran_data.py y lo valida. Si algo no cuadra lanza
  /// [FormatException]: es preferible no mostrar nada a mostrar un Mushaf incompleto.
  factory MushafData.fromJson(Riwaya riwaya, Map<String, dynamic> json) {
    if (json['riwaya'] != riwaya.id) {
      throw FormatException('El archivo no es de ${riwaya.id}');
    }
    final surahs = <MushafSurah>[
      for (final s in json['surahs'] as List<dynamic>)
        MushafSurah((s as Map<String, dynamic>)['id'] as int,
            riwaya == Riwaya.warsh ? _warshFinalNun(s['title'] as String) : s['title'] as String,
            s['ayahs'] as int, s['page'] as int),
    ];
    final pages = <MushafPage>[];
    final rawPages = json['pages'] as List<dynamic>;
    for (var i = 0; i < rawPages.length; i++) {
      pages.add(MushafPage(i + 1, [
        for (final l in rawPages[i] as List<dynamic>) _line(l as List<dynamic>, riwaya),
      ]));
    }
    final first = <int, int>{};
    for (final p in pages) {
      for (final l in p.lines) {
        if (l is TextLine) {
          for (final s in l.segments) {
            first.putIfAbsent(l.sura * 1000 + s.ayah, () => p.number);
          }
        }
      }
    }
    final total = surahs.fold<int>(0, (a, s) => a + s.ayahCount);
    if (pages.length != pageCount ||
        surahs.length != 114 ||
        total != riwaya.ayahCount ||
        first.length != riwaya.ayahCount) {
      throw FormatException(
          '${riwaya.id}: ${pages.length} páginas, ${surahs.length} suras, $total aleyas '
          '(${first.length} localizadas); se esperaban $pageCount, 114 y ${riwaya.ayahCount}');
    }
    return MushafData._(riwaya, (json['credits'] as String?) ?? '', surahs, pages, first);
  }

  static MushafLine _line(List<dynamic> l, Riwaya riwaya) => switch (l[0] as int) {
        0 => HeaderLine(l[1] as int),
        1 => BasmalaLine(riwaya == Riwaya.warsh ? _warshFinalNun(l[1] as String) : l[1] as String),
        2 => TextLine(l[1] as int, [
            for (final s in l[2] as List<dynamic>)
              MushafSegment((s as List<dynamic>)[0] as int,
                  riwaya == Riwaya.warsh ? _warshFinalNun(s[1] as String) : s[1] as String),
          ]),
        _ => throw const FormatException('Tipo de línea desconocido'),
      };
}

/// 32 -> ٣٢ (número de página del Mushaf).
String toArabicDigits(int n) =>
    n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
