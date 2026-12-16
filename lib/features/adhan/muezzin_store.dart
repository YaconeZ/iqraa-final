import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/settings_provider.dart';
import 'muezzin_catalog.dart';

enum MzStatus { idle, downloading, ready, error }

class MzState {
  final MzStatus status;
  final double progress; // 0-1 mientras descarga
  final String? path; // Adhan normal (Dhuhr, Asr, Maghrib, Isha)
  final String? fajrPath; // Adhan de Fajr, si el muezzin tiene uno propio
  final bool hasSource; // siempre hay una fuente: el repositorio (necesita conexión para descargar)
  final int bytes;
  const MzState({
    this.status = MzStatus.idle,
    this.progress = 0,
    this.path,
    this.fajrPath,
    this.hasSource = true,
    this.bytes = 0,
  });

  MzState copyWith({MzStatus? status, double? progress, bool? hasSource, int? bytes}) => MzState(
        status: status ?? this.status,
        progress: progress ?? this.progress,
        path: path,
        fajrPath: fajrPath,
        hasSource: hasSource ?? this.hasSource,
        bytes: bytes ?? this.bytes,
      );
}

class _Job {
  final String url;
  final File part;
  final File dest;
  final int size;
  _Job(this.url, this.dest, this.size) : part = File('${dest.path}.part');
}

/// Descargas del Adhan. Al elegir un muezzin se descargan sus grabaciones (la normal y, si la
/// tiene, la de Fajr) y se guardan en el almacenamiento de la app: suenan sin Internet.
/// Orden de fuentes: archivo incluido en la app → URL de `kMuezzinUrls` → repositorio público
/// (la lista de archivos se consulta en el momento; nada de enlaces inventados).
class MuezzinStore extends StateNotifier<Map<String, MzState>> {
  final SharedPreferences _prefs;
  MuezzinStore(this._prefs) : super({for (final m in kMuezzins) m.id: const MzState()}) {
    refresh();
  }

  static const _minBytes = 20 * 1024; // un Adhan real pesa bastante más: descarta páginas de error
  static const _listKey = 'adhan.repo_listing';
  static const _listAtKey = 'adhan.repo_listing_at';
  final Set<String> _busy = {};

  Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/adhan');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Vuelve a mirar qué hay en disco.
  Future<void> refresh() async {
    final dir = await _dir();
    final next = <String, MzState>{};
    for (final m in kMuezzins) {
      final cur = state[m.id] ?? const MzState();
      if (cur.status == MzStatus.downloading) {
        next[m.id] = cur;
        continue;
      }
      final f = File('${dir.path}/${m.id}.mp3');
      final fj = File('${dir.path}/${m.id}_fajr.mp3');
      if (await f.exists() && await f.length() >= _minBytes) {
        next[m.id] = MzState(
          status: MzStatus.ready,
          path: f.path,
          fajrPath: (await fj.exists() && await fj.length() >= _minBytes) ? fj.path : null,
          bytes: await f.length(),
        );
      } else {
        next[m.id] = const MzState();
      }
    }
    if (mounted) state = next;
  }

  void _set(String id, MzState s) {
    if (mounted) state = {...state, id: s};
  }

  /// Ruta local si ya está descargado (con [fajr], la de Fajr si existe; si no, la normal).
  String? localPath(String id, {bool fajr = false}) {
    final s = state[id];
    if (s == null || s.status != MzStatus.ready) return null;
    return fajr ? (s.fajrPath ?? s.path) : s.path;
  }

  // ------------------------------------------------------------ fuentes

  /// Lista del repositorio reducida a los archivos de nuestros muezzines (caché de 24 h).
  Future<List<Map<String, dynamic>>> _listing() async {
    final cached = _prefs.getString(_listKey);
    final at = _prefs.getInt(_listAtKey) ?? 0;
    List<Map<String, dynamic>>? fromCache() {
      if (cached == null) return null;
      try {
        return [for (final e in jsonDecode(cached) as List) Map<String, dynamic>.from(e as Map)];
      } catch (_) {
        return null;
      }
    }

    if (cached != null && DateTime.now().millisecondsSinceEpoch - at < 24 * 3600 * 1000) {
      final c = fromCache();
      if (c != null && c.isNotEmpty) return c;
    }
    try {
      final res = await http
          .get(Uri.parse(kAdhanRepoApi), headers: {'Accept': 'application/vnd.github+json'})
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
      final all = [for (final e in jsonDecode(utf8.decode(res.bodyBytes)) as List) Map<String, dynamic>.from(e as Map)];
      final slim = <Map<String, dynamic>>[];
      for (final e in all) {
        final name = (e['name'] as String?) ?? '';
        if (e['type'] == 'file' && name.toLowerCase().endsWith('.mp3') && kMuezzins.any((m) => selectAdhanFiles([e], m).regular != null || selectAdhanFiles([e], m).fajr != null)) {
          slim.add({'type': 'file', 'name': name, 'size': e['size'], 'download_url': e['download_url']});
        }
      }
      await _prefs.setString(_listKey, jsonEncode(slim));
      await _prefs.setInt(_listAtKey, DateTime.now().millisecondsSinceEpoch);
      return slim;
    } catch (e) {
      final c = fromCache(); // sin conexión o límite de la API: se usa la última lista conocida
      if (c != null && c.isNotEmpty) return c;
      rethrow;
    }
  }

  Future<List<_Job>> _jobs(String id, Directory dir) async {
    final dest = File('${dir.path}/$id.mp3');
    final destFajr = File('${dir.path}/${id}_fajr.mp3');
    final direct = kMuezzinUrls[id] ?? '';
    if (direct.isNotEmpty) return [_Job(direct, dest, 0)];
    final choice = selectAdhanFiles(await _listing(), muezzinById(id));
    final regular = choice.regular ?? choice.fajr;
    if (regular == null) throw const FormatException('no hay grabaciones de este muezzin');
    return [
      _Job(regular.url, dest, regular.size),
      if (choice.fajr != null && choice.regular != null) _Job(choice.fajr!.url, destFajr, choice.fajr!.size),
    ];
  }

  Future<void> _fetch(http.Client client, _Job job, void Function(int bytes) onBytes) async {
    final res = await client.send(http.Request('GET', Uri.parse(job.url))).timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
    if ((res.headers['content-type'] ?? '').toLowerCase().contains('text/html')) throw const FormatException('no es audio');
    final sink = job.part.openWrite();
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        onBytes(chunk.length);
      }
    } finally {
      await sink.close();
    }
    if (await job.part.length() < _minBytes) {
      await job.part.delete();
      throw const FormatException('archivo demasiado pequeño');
    }
  }

  // ------------------------------------------------------------ acciones

  Future<void> download(String id) async {
    if (state[id]?.status == MzStatus.ready) return;
    if (!_busy.add(id)) return;
    _set(id, const MzState(status: MzStatus.downloading));
    final client = http.Client();
    try {
      final dir = await _dir();

      // 1) Archivo incluido en la app.
      Uint8List? bundled;
      try {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        if (manifest.listAssets().contains('assets/adhan/$id.mp3')) {
          final data = await rootBundle.load('assets/adhan/$id.mp3');
          bundled = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        }
      } catch (_) {}
      final dest = File('${dir.path}/$id.mp3');
      final destFajr = File('${dir.path}/${id}_fajr.mp3');
      if (bundled != null) {
        await File('${dest.path}.part').writeAsBytes(bundled, flush: true);
        if (await destFajr.exists()) await destFajr.delete();
        if (await dest.exists()) await dest.delete();
        await File('${dest.path}.part').rename(dest.path);
      } else {
        // 2) URL configurada o 3) repositorio.
        final jobs = await _jobs(id, dir);
        final total = jobs.fold<int>(0, (a, j) => a + j.size);
        var done = 0, lastPct = -1;
        for (final job in jobs) {
          await _fetch(client, job, (n) {
            done += n;
            if (total > 0) {
              final pct = done * 100 ~/ total;
              if (pct != lastPct) {
                lastPct = pct;
                _set(id, MzState(status: MzStatus.downloading, progress: (done / total).clamp(0.0, 1.0).toDouble()));
              }
            }
          });
        }
        if (jobs.length == 1 && await destFajr.exists()) await destFajr.delete();
        for (final job in jobs) {
          if (await job.dest.exists()) await job.dest.delete();
          await job.part.rename(job.dest.path);
        }
      }
      _set(id, const MzState()); // sale del estado «descargando» para que refresh() lea el disco
      await refresh();
    } catch (_) {
      _set(id, const MzState(status: MzStatus.error));
    } finally {
      client.close();
      _busy.remove(id);
    }
  }

  /// Usa un archivo de audio elegido por el usuario (su propia grabación) para este muezzin.
  Future<bool> importFile(String id, String sourcePath) async {
    try {
      final src = File(sourcePath);
      if (!await src.exists() || await src.length() < _minBytes) return false;
      final dir = await _dir();
      final file = File('${dir.path}/$id.mp3');
      final part = File('${file.path}.part');
      await src.copy(part.path);
      if (await file.exists()) await file.delete();
      await part.rename(file.path);
      final fj = File('${dir.path}/${id}_fajr.mp3');
      if (await fj.exists()) await fj.delete(); // su archivo se usa para todas las oraciones
      await refresh();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> delete(String id) async {
    try {
      final dir = await _dir();
      for (final n in ['$id.mp3', '${id}_fajr.mp3']) {
        final f = File('${dir.path}/$n');
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    _set(id, const MzState());
  }
}

final muezzinStoreProvider =
    StateNotifierProvider<MuezzinStore, Map<String, MzState>>((ref) => MuezzinStore(ref.read(prefsProvider)));
