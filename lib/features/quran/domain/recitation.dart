import 'riwaya.dart';

/// Un recitador con UNA recitación concreta (un «moshaf» de MP3Quran) de la riwaya elegida.
class Recitation {
  final Riwaya riwaya;
  final int reciterId;
  final String reciterName;
  final int moshafId;

  /// Nombre de MP3Quran, p. ej. «حفص عن عاصم - مرتل».
  final String moshafName;
  final String server;

  /// Suras que ese recitador tiene grabadas con esta recitación.
  final Set<int> suras;

  /// Id de la lectura con tiempos por aleya (`ayat_timing`), si MP3Quran la tiene.
  final int? timingReadId;

  const Recitation({
    required this.riwaya,
    required this.reciterId,
    required this.reciterName,
    required this.moshafId,
    required this.moshafName,
    required this.server,
    required this.suras,
    this.timingReadId,
  });

  String get key => '$moshafId';
  bool get hasTimings => timingReadId != null;

  /// Un archivo por sura: «<servidor>/<NNN>.mp3».
  Uri audioUri(int sura) {
    var base = server.replaceFirst('http://', 'https://');
    if (!base.endsWith('/')) base = '$base/';
    return Uri.parse('$base${sura.toString().padLeft(3, '0')}.mp3');
  }

  Recitation copyWith({Set<int>? suras, int? timingReadId}) => Recitation(
        riwaya: riwaya,
        reciterId: reciterId,
        reciterName: reciterName,
        moshafId: moshafId,
        moshafName: moshafName,
        server: server,
        suras: suras ?? this.suras,
        timingReadId: timingReadId ?? this.timingReadId,
      );

  Map<String, dynamic> toJson() => {
        'riwaya': riwaya.id,
        'reciterId': reciterId,
        'reciter': reciterName,
        'moshafId': moshafId,
        'moshaf': moshafName,
        'server': server,
        'suras': (suras.toList()..sort()),
        if (timingReadId != null) 'read': timingReadId,
      };

  static Recitation? fromJson(Map<String, dynamic> j) {
    final r = Riwaya.fromId(j['riwaya'] as String?);
    if (r == null) return null;
    return Recitation(
      riwaya: r,
      reciterId: j['reciterId'] as int,
      reciterName: j['reciter'] as String,
      moshafId: j['moshafId'] as int,
      moshafName: j['moshaf'] as String,
      server: j['server'] as String,
      suras: {for (final s in j['suras'] as List<dynamic>) s as int},
      timingReadId: j['read'] as int?,
    );
  }
}

/// Tiempo (ms) de una aleya dentro del audio de la sura.
class AyahSpan {
  final int ayah, startMs, endMs;
  const AyahSpan(this.ayah, this.startMs, this.endMs);
}

class TimingParse {
  final AyahTimings? timings;

  /// Motivo por el que NO hay resaltado fiable (se muestra al usuario); `null` si no aplica.
  final String? problem;
  const TimingParse(this.timings, this.problem);
  static const none = TimingParse(null, null);
}

/// Tiempos por aleya de UNA sura de UNA recitación. Solo se crean si cuadran exactamente
/// con la numeración del texto: nunca se simula una sincronización.
class AyahTimings {
  final int sura;
  final List<AyahSpan> spans; // aleyas 1..N, en orden
  const AyahTimings(this.sura, this.spans);

  AyahSpan? spanOf(int ayah) => (ayah >= 1 && ayah <= spans.length) ? spans[ayah - 1] : null;

  /// Aleya que suena en [ms]; `null` antes de la primera (istiʿadha / basmala iniciales).
  int? ayahAt(int ms) {
    if (spans.isEmpty || ms < spans.first.startMs) return null;
    var lo = 0, hi = spans.length - 1;
    while (lo < hi) {
      final mid = (lo + hi + 1) >> 1;
      if (spans[mid].startMs <= ms) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return spans[lo].ayah;
  }

  /// Convierte la respuesta de `ayat_timing` de MP3Quran (la aleya 0 es la introducción).
  static TimingParse parse(List<dynamic> json, {required int sura, required int expectedAyahs}) {
    final spans = <AyahSpan>[];
    for (final e in json) {
      if (e is! Map) continue;
      final a = _int(e['ayah']), s = _int(e['start_time']), en = _int(e['end_time']);
      if (a == null || s == null || en == null) {
        return const TimingParse(null, 'Datos de tiempo incompletos');
      }
      if (a == 0) continue;
      spans.add(AyahSpan(a, s, en));
    }
    spans.sort((x, y) => x.ayah.compareTo(y.ayah));
    if (spans.length != expectedAyahs) {
      return TimingParse(
          null,
          'El recitador marca ${spans.length} aleyas y el texto tiene $expectedAyahs: '
          'no se resalta para no desincronizar.');
    }
    for (var i = 0; i < spans.length; i++) {
      final bad = spans[i].ayah != i + 1 ||
          spans[i].endMs < spans[i].startMs ||
          (i > 0 && spans[i].startMs < spans[i - 1].startMs);
      if (bad) return TimingParse(null, 'Los tiempos de la aleya ${i + 1} no son fiables.');
    }
    return TimingParse(AyahTimings(sura, spans), null);
  }

  static int? _int(Object? v) => v is num ? v.round() : int.tryParse('$v');
}
