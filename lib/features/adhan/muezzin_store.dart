import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'muezzin_catalog.dart';

enum MzStatus { idle, downloading, ready, error }

class MzState {
  final MzStatus status;
  final double progress; // 0-1 mientras descarga
  final String? path; // archivo local cuando está listo
  final bool hasSource; // hay URL configurada o archivo incluido en la app
  final int bytes;
  const MzState({this.status = MzStatus.idle, this.progress = 0, this.path, this.hasSource = false, this.bytes = 0});

  MzState copyWith({MzStatus? status, double? progress, String? path, bool clearPath = false, bool? hasSource, int? bytes}) =>
      MzState(
        status: status ?? this.status,
        progress: progress ?? this.progress,
        path: clearPath ? null : (path ?? this.path),
        hasSource: hasSource ?? this.hasSource,
        bytes: bytes ?? this.bytes,
      );
}

/// Descargas del Adhan: guarda el audio en el almacenamiento local de la app para que suene
/// sin Internet. Si el audio viene incluido en la app (`assets/adhan/<id>.mp3`) se copia;
/// si hay una URL configurada, se descarga con progreso. Sin ninguna de las dos no hay audio:
/// no se inventa nada (ver `muezzin_catalog.dart`).
class MuezzinStore extends StateNotifier<Map<String, MzState>> {
  MuezzinStore() : super({for (final m in kMuezzins) m.id: const MzState()}) {
    refresh();
  }

  static const _minBytes = 20 * 1024; // un Adhan real pesa bastante más: descarta páginas de error
  final Set<String> _busy = {};

  Future<Directory> _dir() async {
    final base = await getApplicationSupportDirectory();
    final d = Directory('${base.path}/adhan');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// Vuelve a mirar qué hay en disco y qué fuentes hay configuradas.
  Future<void> refresh() async {
    Set<String> bundled = {};
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      bundled = manifest.listAssets().where((a) => a.startsWith('assets/adhan/') && a.endsWith('.mp3')).toSet();
    } catch (_) {}
    final dir = await _dir();
    final next = <String, MzState>{};
    for (final m in kMuezzins) {
      final cur = state[m.id] ?? const MzState();
      final hasSource = bundled.contains('assets/adhan/${m.id}.mp3') || (kMuezzinUrls[m.id] ?? '').isNotEmpty;
      final f = File('${dir.path}/${m.id}.mp3');
      if (cur.status == MzStatus.downloading) {
        next[m.id] = cur.copyWith(hasSource: hasSource);
      } else if (await f.exists() && await f.length() >= _minBytes) {
        next[m.id] = MzState(status: MzStatus.ready, path: f.path, hasSource: hasSource, bytes: await f.length());
      } else {
        next[m.id] = MzState(hasSource: hasSource);
      }
    }
    if (mounted) state = next;
  }

  void _set(String id, MzState s) {
    if (mounted) state = {...state, id: s};
  }

  /// Ruta local si ya está descargado; si no, null.
  String? localPath(String id) {
    final s = state[id];
    return (s != null && s.status == MzStatus.ready) ? s.path : null;
  }

  Future<void> download(String id) async {
    if (!_busy.add(id)) return;
    final prev = state[id] ?? const MzState();
    _set(id, prev.copyWith(status: MzStatus.downloading, progress: 0));
    try {
      final dir = await _dir();
      final file = File('${dir.path}/$id.mp3');
      final part = File('${file.path}.part');
      Uint8List? bundled;
      try {
        final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
        if (manifest.listAssets().contains('assets/adhan/$id.mp3')) {
          final data = await rootBundle.load('assets/adhan/$id.mp3');
          bundled = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        }
      } catch (_) {}

      if (bundled != null) {
        await part.writeAsBytes(bundled, flush: true);
      } else {
        final url = kMuezzinUrls[id] ?? '';
        if (url.isEmpty) throw const FormatException('sin fuente');
        final client = http.Client();
        try {
          final res = await client.send(http.Request('GET', Uri.parse(url))).timeout(const Duration(seconds: 25));
          if (res.statusCode != 200) throw HttpException('HTTP ${res.statusCode}');
          final type = (res.headers['content-type'] ?? '').toLowerCase();
          if (type.contains('text/html')) throw const FormatException('no es audio');
          final total = res.contentLength ?? 0;
          final sink = part.openWrite();
          var got = 0;
          var lastShown = -1;
          try {
            await for (final chunk in res.stream) {
              sink.add(chunk);
              got += chunk.length;
              if (total > 0) {
                final pct = (got * 100 ~/ total);
                if (pct != lastShown) {
                  lastShown = pct;
                  _set(id, (state[id] ?? prev).copyWith(status: MzStatus.downloading, progress: got / total));
                }
              }
            }
          } finally {
            await sink.close();
          }
        } finally {
          client.close();
        }
      }
      if (await part.length() < _minBytes) {
        await part.delete();
        throw const FormatException('archivo demasiado pequeño');
      }
      if (await file.exists()) await file.delete();
      await part.rename(file.path);
      _set(id, MzState(status: MzStatus.ready, path: file.path, hasSource: true, bytes: await file.length()));
    } catch (_) {
      _set(id, (state[id] ?? prev).copyWith(status: MzStatus.error, progress: 0));
    } finally {
      _busy.remove(id);
    }
  }

  /// Usa un archivo de audio elegido por el usuario (su propia grabación) como Adhan de este
  /// muezzin: se copia al almacenamiento de la app y suena sin Internet.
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
      _set(id, MzState(status: MzStatus.ready, path: file.path, hasSource: true, bytes: await file.length()));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> delete(String id) async {
    try {
      final dir = await _dir();
      final f = File('${dir.path}/$id.mp3');
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final cur = state[id] ?? const MzState();
    _set(id, MzState(hasSource: cur.hasSource));
  }
}

final muezzinStoreProvider = StateNotifierProvider<MuezzinStore, Map<String, MzState>>((ref) => MuezzinStore());
