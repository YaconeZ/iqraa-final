import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../domain/recitation.dart';
import '../domain/riwaya.dart';
import 'mp3quran_api.dart';

/// Caché en disco de respuestas JSON, para listar recitadores y tiempos sin conexión.
class JsonDiskCache {
  Directory? _dir;

  Future<Directory> _root() async {
    final d = _dir;
    if (d != null) return d;
    final base = await getApplicationSupportDirectory();
    final dir = Directory('${base.path}/quran_cache');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return _dir = dir;
  }

  Future<Map<String, dynamic>?> read(String name) async {
    try {
      final f = File('${(await _root()).path}/$name.json');
      if (!f.existsSync()) return null;
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String name, Map<String, dynamic> json) async {
    try {
      await File('${(await _root()).path}/$name.json').writeAsString(jsonEncode(json));
    } catch (_) {}
  }
}

/// Recitadores y tiempos de MP3Quran, ya filtrados y comprobados para cada riwaya.
class QuranCatalog {
  QuranCatalog(this.api, this.cache);
  final Mp3QuranApi api;
  final JsonDiskCache cache;
  final Map<Riwaya, List<Recitation>> _mem = {};
  static const _ttl = Duration(hours: 12);

  Future<List<Recitation>> recitations(Riwaya riwaya, {bool refresh = false}) async {
    final inMemory = _mem[riwaya];
    if (!refresh && inMemory != null) return inMemory;
    final cached = await cache.read('catalog_${riwaya.id}');
    List<Recitation>? stale;
    if (cached != null) {
      stale = _decode(cached);
      final at = DateTime.fromMillisecondsSinceEpoch(cached['at'] as int? ?? 0);
      if (!refresh && stale.isNotEmpty && DateTime.now().difference(at) < _ttl) {
        return _mem[riwaya] = stale;
      }
    }
    try {
      final fresh = await _fetch(riwaya);
      _mem[riwaya] = fresh;
      await cache.write('catalog_${riwaya.id}', {
        'at': DateTime.now().millisecondsSinceEpoch,
        'items': [for (final r in fresh) r.toJson()],
      });
      return fresh;
    } catch (_) {
      if (stale != null && stale.isNotEmpty) return _mem[riwaya] = stale; // sin red: lo último que había
      rethrow;
    }
  }

  List<Recitation> _decode(Map<String, dynamic> j) => [
        for (final e in (j['items'] as List<dynamic>? ?? const []))
          if (Recitation.fromJson(e as Map<String, dynamic>) case final r?) r,
      ];

  Future<List<Recitation>> _fetch(Riwaya riwaya) async {
    final ids = [
      for (final r in await api.riwayat())
        if (riwaya.matchesApiName(r.name)) r.id,
    ];
    if (ids.isEmpty) throw const ApiException('MP3Quran no lista esta recitación');
    final byMoshaf = <int, Recitation>{};
    for (final id in ids) {
      for (final rec in await api.recitationsFor(riwaya, id)) {
        byMoshaf.putIfAbsent(rec.moshafId, () => rec);
      }
    }
    // Lecturas con tiempos por aleya: solo las de ESTA riwaya, cruzadas por carpeta de audio.
    final reads = <String, int>{};
    try {
      for (final tr in await api.timingReads()) {
        if (riwaya.matchesApiName(tr.rewaya)) reads[normalizeServer(tr.folderUrl)] = tr.id;
      }
    } catch (_) {/* sin tiempos: se escucha igual, sin resaltado */}
    final list = [for (final rec in byMoshaf.values) _withTiming(rec, reads)];
    list.sort((a, b) {
      if (a.hasTimings != b.hasTimings) return a.hasTimings ? -1 : 1;
      return a.reciterName.compareTo(b.reciterName);
    });
    return list;
  }

  Recitation _withTiming(Recitation rec, Map<String, int> reads) {
    final read = reads[normalizeServer(rec.server)];
    return read == null ? rec : rec.copyWith(timingReadId: read);
  }

  /// Tiempos por aleya de una sura. Si no existen o no cuadran con el texto devuelve el motivo
  /// (nunca se inventa una sincronización).
  Future<TimingParse> timings(Recitation rec, int sura, int expectedAyahs) async {
    final read = rec.timingReadId;
    if (read == null) {
      return const TimingParse(
          null, 'Este recitador no tiene tiempos por aleya: se escucha sin resaltado.');
    }
    final name = 'timing_${read}_$sura';
    final cached = await cache.read(name);
    List<dynamic>? raw = cached?['items'] as List<dynamic>?;
    var fromNet = false;
    if (raw == null) {
      try {
        raw = await api.ayahTimings(read, sura);
        fromNet = true;
      } catch (_) {
        return const TimingParse(null, 'Sin conexión para cargar los tiempos: sin resaltado.');
      }
    }
    final parsed = AyahTimings.parse(raw, sura: sura, expectedAyahs: expectedAyahs);
    if (fromNet && parsed.timings != null) await cache.write(name, {'items': raw});
    return parsed;
  }

  /// Nombres de sura traducidos (p. ej. «es»); vacío si no hay red ni caché.
  Future<Map<int, String>> suraNames(String language) async {
    final name = 'suwar_$language';
    final cached = await cache.read(name);
    if (cached != null) {
      return {for (final e in cached.entries) int.parse(e.key): e.value as String};
    }
    try {
      final names = await api.suwar(language);
      if (names.isNotEmpty) await cache.write(name, {for (final e in names.entries) '${e.key}': e.value});
      return names;
    } catch (_) {
      return {};
    }
  }
}

final quranCatalogProvider = Provider<QuranCatalog>((_) => QuranCatalog(Mp3QuranApi(), JsonDiskCache()));
