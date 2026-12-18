import 'riwaya.dart';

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

class MushafSegment {
  final int ayah;
  final String text;
  const MushafSegment(this.ayah, this.text);
}

sealed class MushafLine {
  const MushafLine();
}

final class HeaderLine extends MushafLine {
  final int sura;
  const HeaderLine(this.sura);
}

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
  final String title;
  final int ayahCount;
  final int page;
  const MushafSurah(this.id, this.title, this.ayahCount, this.page);
  String get name => title.startsWith(_prefix) ? title.substring(_prefix.length) : title;
}

class MushafPage {
  final int number;
  final List<MushafLine> lines;
  const MushafPage(this.number, this.lines);
}

class MushafData {
  final Riwaya riwaya;
  final String credits;
  final List<MushafSurah> surahs;
  final List<MushafPage> pages;
  final Map<int, int> _firstPage;

  const MushafData._(this.riwaya, this.credits, this.surahs, this.pages, this._firstPage);

  int get pageCount => pages.length;
  MushafSurah surah(int id) => surahs[id - 1];
  int? pageOf(int sura, int ayah) => _firstPage[sura * 1000 + ayah];
  bool hasAyah(int sura, int ayah) => _firstPage.containsKey(sura * 1000 + ayah);

  int suraOnPage(int page) {
    for (final l in pages[page - 1].lines) {
      if (l is HeaderLine) return l.sura;
      if (l is TextLine) return l.sura;
    }
    return 1;
  }

  AyahRef? firstAyahOnPage(int page) {
    for (final l in pages[page - 1].lines) {
      if (l is TextLine && l.segments.isNotEmpty) return AyahRef(l.sura, l.segments.first.ayah);
    }
    return null;
  }

  /// Lee el formato histórico usado por Hafs.
  factory MushafData.fromJson(Riwaya riwaya, Map<String, dynamic> json) {
    if (json['riwaya'] != riwaya.id) throw FormatException('El archivo no es de ${riwaya.id}');
    final surahs = <MushafSurah>[
      for (final raw in json['surahs'] as List<dynamic>)
        MushafSurah((raw as Map<String, dynamic>)['id'] as int, raw['title'] as String,
            raw['ayahs'] as int, raw['page'] as int),
    ];
    final pages = <MushafPage>[];
    final rawPages = json['pages'] as List<dynamic>;
    for (var i = 0; i < rawPages.length; i++) {
      pages.add(MushafPage(i + 1, [for (final l in rawPages[i] as List<dynamic>) _line(l as List<dynamic>)]));
    }
    return _finish(riwaya, (json['credits'] as String?) ?? '', surahs, pages);
  }

  /// Lee exclusivamente el quran.json nuevo: no depende de ningún Mushaf Warsh anterior.
  factory MushafData.fromWarshSourceJson(List<dynamic> raw, {List<String> names = const []}) {
    if (raw.length != 114) throw const FormatException('El quran.json debe contener 114 suras');
    final pages = <MushafPage>[];
    final surahs = <MushafSurah>[];
    var current = <MushafLine>[];
    void flush() {
      if (current.isNotEmpty) {
        pages.add(MushafPage(pages.length + 1, List.unmodifiable(current)));
        current = <MushafLine>[];
      }
    }
    void addLine(MushafLine line) {
      if (current.length >= 15) flush();
      current.add(line);
    }

    for (final rawSurah in raw) {
      final s = rawSurah as Map<String, dynamic>;
      final sid = s['id'] as int;
      final verses = s['verses'] as List<dynamic>;
      addLine(HeaderLine(sid));
      surahs.add(MushafSurah(sid, 'سُورَةُ ${names.length >= sid ? names[sid - 1] : sid}', verses.length, 1));
      for (final rawVerse in verses) {
        final v = rawVerse as Map<String, dynamic>;
        final aid = v['id'] as int;
        final text = v['text'] as String;
        final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
        var line = <String>[];
        for (final word in words) {
          if (line.isNotEmpty && '${line.join(' ')} $word'.length > 44) {
            addLine(TextLine(sid, [MushafSegment(aid, line.join(' '))]));
            line = <String>[];
          }
          line.add(word);
        }
        if (line.isNotEmpty) {
          addLine(TextLine(sid, [MushafSegment(aid, line.join(' '))]));
        }
      }
    }
    flush();
    final result = _finish(Riwaya.warsh, 'quran.json proporcionado por el usuario', surahs, pages);
    // _finish reconstruye el mapa con la primera página real y evita errores en límites.
    return result;
  }

  static MushafData _finish(Riwaya riwaya, String credits, List<MushafSurah> surahs, List<MushafPage> pages) {
    final first = <int, int>{};
    final surahPages = <int, int>{};
    for (final p in pages) {
      for (final l in p.lines) {
        if (l is HeaderLine) surahPages.putIfAbsent(l.sura, () => p.number);
        if (l is TextLine) {
          for (final s in l.segments) first.putIfAbsent(l.sura * 1000 + s.ayah, () => p.number);
        }
      }
    }
    final total = surahs.fold<int>(0, (a, s) => a + s.ayahCount);
    final expected = riwaya.ayahCount;
    if (surahs.length != 114 || total != expected || first.length != expected) {
      throw FormatException('${riwaya.id}: datos incompletos ($total/$expected aleyas, ${first.length} localizadas)');
    }
    final indexedSurahs = [
      for (final s in surahs) MushafSurah(s.id, s.title, s.ayahCount, surahPages[s.id] ?? s.page),
    ];
    return MushafData._(riwaya, credits, indexedSurahs, pages, first);
  }

  static MushafLine _line(List<dynamic> l) => switch (l[0] as int) {
        0 => HeaderLine(l[1] as int),
        1 => BasmalaLine(l[1] as String),
        2 => TextLine(l[1] as int, [
            for (final s in l[2] as List<dynamic>) MushafSegment((s as List<dynamic>)[0] as int, s[1] as String),
          ]),
        _ => throw const FormatException('Tipo de línea desconocido'),
      };
}

String toArabicDigits(int n) => n.toString().split('').map((c) => '٠١٢٣٤٥٦٧٨٩'[int.parse(c)]).join();
