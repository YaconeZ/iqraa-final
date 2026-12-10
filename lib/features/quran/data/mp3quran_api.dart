import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/recitation.dart';
import '../domain/riwaya.dart';

class ApiException implements Exception {
  final String message;
  const ApiException(this.message);
  @override
  String toString() => message;
}

class TimingRead {
  final int id;
  final String rewaya;
  final String folderUrl;
  const TimingRead(this.id, this.rewaya, this.folderUrl);
}

int? _asInt(Object? v) => v is num ? v.round() : int.tryParse('$v');

/// «1,2,3,» -> {1,2,3}. Solo valores de 1 a 114.
Set<int> parseSurahList(Object? raw) => {
      for (final p in '$raw'.split(','))
        if (int.tryParse(p.trim()) case final n? when n >= 1 && n <= 114) n,
    };

/// Quita esquema y barra final para poder comparar la carpeta de audio de un recitador con la
/// de su lectura de tiempos.
String normalizeServer(String url) =>
    url.trim().toLowerCase().replaceFirst(RegExp(r'^https?://'), '').replaceFirst(RegExp(r'/+$'), '');

/// Respuesta de `reciters` -> recitaciones de la riwaya pedida. Una recitación solo se acepta
/// si su NOMBRE es de esa riwaya (nunca solo por el filtro del servidor) y trae suras.
List<Recitation> parseReciters(Object? json, Riwaya riwaya) {
  final list = json is Map ? json['reciters'] : null;
  final out = <Recitation>[];
  if (list is! List) return out;
  for (final r in list) {
    if (r is! Map) continue;
    final reciterId = _asInt(r['id']);
    final reciterName = r['name'];
    final moshafs = r['moshaf'];
    if (reciterId == null || reciterName is! String || moshafs is! List) continue;
    for (final m in moshafs) {
      if (m is! Map) continue;
      final name = m['name'];
      final id = _asInt(m['id']);
      final server = m['server'];
      if (name is! String || id == null || server is! String) continue;
      if (!riwaya.matchesApiName(name)) continue;
      final suras = parseSurahList(m['surah_list']);
      if (suras.isEmpty) continue;
      out.add(Recitation(
        riwaya: riwaya,
        reciterId: reciterId,
        reciterName: reciterName,
        moshafId: id,
        moshafName: name,
        server: server,
        suras: suras,
      ));
    }
  }
  return out;
}

List<TimingRead> parseTimingReads(Object? json) {
  final list = json is List ? json : (json is Map ? (json['reads'] ?? json['data']) : null);
  final out = <TimingRead>[];
  if (list is! List) return out;
  for (final e in list) {
    if (e is! Map) continue;
    final id = _asInt(e['id']);
    final folder = e['folder_url'];
    if (id == null || folder is! String) continue;
    out.add(TimingRead(id, '${e['rewaya'] ?? ''}', folder));
  }
  return out;
}

/// Cliente de la API v3 de MP3Quran (documentada en mp3quran.net/api; sigue activa mientras
/// se migra a la v4). Solo usa endpoints y campos de esa documentación.
class Mp3QuranApi {
  static const base = 'https://www.mp3quran.net/api/v3';
  final http.Client _client;
  Mp3QuranApi([http.Client? client]) : _client = client ?? http.Client();

  Future<Object?> _get(String path, [Map<String, String>? query]) async {
    final uri = Uri.parse('$base/$path').replace(queryParameters: query);
    try {
      final res = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) throw ApiException('MP3Quran respondió ${res.statusCode}');
      return jsonDecode(utf8.decode(res.bodyBytes));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('No se pudo conectar con MP3Quran');
    }
  }

  /// Lista de riwayat de la API: id y nombre en árabe.
  Future<List<({int id, String name})>> riwayat() async {
    final json = await _get('riwayat', {'language': 'ar'});
    final list = json is Map ? json['riwayat'] : null;
    return [
      if (list is List)
        for (final e in list)
          if (e is Map && _asInt(e['id']) != null && e['name'] is String)
            (id: _asInt(e['id'])!, name: e['name'] as String),
    ];
  }

  Future<List<Recitation>> recitationsFor(Riwaya riwaya, int rewayaId) async =>
      parseReciters(await _get('reciters', {'language': 'ar', 'rewaya': '$rewayaId'}), riwaya);

  Future<List<TimingRead>> timingReads() async => parseTimingReads(await _get('ayat_timing/reads'));

  Future<List<dynamic>> ayahTimings(int read, int sura) async {
    final json = await _get('ayat_timing', {'surah': '$sura', 'read': '$read'});
    if (json is List) return json;
    if (json is Map) {
      for (final v in json.values) {
        if (v is List) return v;
      }
    }
    throw const ApiException('Respuesta de tiempos no válida');
  }

  /// Nombres de sura en otro idioma (para mostrar la traducción junto al nombre árabe).
  Future<Map<int, String>> suwar(String language) async {
    final json = await _get('suwar', {'language': language});
    final list = json is Map ? json['suwar'] : null;
    return {
      if (list is List)
        for (final e in list)
          if (e is Map && _asInt(e['id']) != null && e['name'] is String)
            _asInt(e['id'])!: e['name'] as String,
    };
  }
}
