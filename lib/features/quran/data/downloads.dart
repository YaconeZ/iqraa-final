import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../domain/recitation.dart';
import '../domain/riwaya.dart';

String dlKey(int moshafId, int sura) => '${moshafId}_$sura';

/// Una sura ya descargada, con lo necesario para listarla y reproducirla sin conexión.
class DownloadedItem {
  final int moshafId, sura, bytes;
  final String riwayaId, reciterName, moshafName, server;
  const DownloadedItem({
    required this.moshafId,
    required this.sura,
    required this.bytes,
    required this.riwayaId,
    required this.reciterName,
    required this.moshafName,
    required this.server,
  });

  String get key => dlKey(moshafId, sura);

  Map<String, dynamic> toJson() => {
        'moshafId': moshafId,
        'sura': sura,
        'bytes': bytes,
        'riwaya': riwayaId,
        'reciter': reciterName,
        'moshaf': moshafName,
        'server': server,
      };

  static DownloadedItem fromJson(Map<String, dynamic> j) => DownloadedItem(
        moshafId: j['moshafId'] as int,
        sura: j['sura'] as int,
        bytes: j['bytes'] as int,
        riwayaId: j['riwaya'] as String,
        reciterName: j['reciter'] as String,
        moshafName: j['moshaf'] as String,
        server: j['server'] as String,
      );

  /// Recitación mínima para reproducir lo descargado de este recitador.
  Recitation toRecitation(Set<int> suras) => Recitation(
        riwaya: Riwaya.fromId(riwayaId) ?? Riwaya.hafs,
        reciterId: 0,
        reciterName: reciterName,
        moshafId: moshafId,
        moshafName: moshafName,
        server: server,
        suras: suras,
      );
}

enum DlStatus { downloading, paused, error }

class DlProgress {
  final DlStatus status;
  final int received, total;
  final String? error;

  /// A qué sura y recitador corresponde (para listarla en «Descargas» mientras se baja).
  final DownloadedItem? item;
  const DlProgress(this.status, this.received, this.total, [this.error, this.item]);

  DlProgress withItem(DownloadedItem? i) => DlProgress(status, received, total, error, i);

  /// 0..1, o `null` si el servidor no indicó el tamaño.
  double? get fraction => total > 0 ? (received / total).clamp(0.0, 1.0).toDouble() : null;
}

class DownloadsState {
  final Map<String, DlProgress> active;
  final Map<String, DownloadedItem> done;
  const DownloadsState({this.active = const {}, this.done = const {}});
}

enum _Intent { pause, cancel }

/// Descargas por decisión del usuario, con pausa, reanudación (Range) y cancelación.
/// Los archivos van a la carpeta de documentos de la app; nada se descarga solo.
class DownloadsNotifier extends StateNotifier<DownloadsState> {
  DownloadsNotifier() : super(const DownloadsState()) {
    _load();
  }

  String? _rootPath;
  final Map<String, http.Client> _clients = {};
  final Map<String, _Intent> _intent = {};
  final Map<String, DownloadedItem> _meta = {};

  Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/quran_audio');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    _rootPath = dir.path;
    return dir;
  }

  static String _name(int sura) => sura.toString().padLeft(3, '0');

  Future<void> _load() async {
    try {
      final dir = await _dir();
      final index = File('${dir.path}/index.json');
      final done = <String, DownloadedItem>{};
      if (index.existsSync()) {
        for (final e in jsonDecode(await index.readAsString()) as List<dynamic>) {
          final item = DownloadedItem.fromJson(e as Map<String, dynamic>);
          if (File('${dir.path}/${item.moshafId}/${_name(item.sura)}.mp3').existsSync()) {
            done[item.key] = item;
          }
        }
      }
      if (mounted) state = DownloadsState(active: state.active, done: done);
    } catch (_) {/* sin índice legible: empieza vacío */}
  }

  Future<void> _saveIndex() async {
    try {
      final dir = await _dir();
      await File('${dir.path}/index.json')
          .writeAsString(jsonEncode([for (final d in state.done.values) d.toJson()]));
    } catch (_) {}
  }

  /// Ruta del archivo si la sura está descargada (para reproducirla sin red).
  String? localPath(int moshafId, int sura) {
    final root = _rootPath;
    if (root == null || !state.done.containsKey(dlKey(moshafId, sura))) return null;
    return '$root/$moshafId/${_name(sura)}.mp3';
  }

  void _setActive(String key, DlProgress? p) {
    if (!mounted) return;
    final next = Map<String, DlProgress>.of(state.active);
    if (p == null) {
      next.remove(key);
    } else {
      next[key] = p.withItem(_meta[key]);
    }
    state = DownloadsState(active: next, done: state.done);
  }

  /// Empieza o reanuda la descarga de una sura.
  Future<void> start(Recitation rec, int sura) async {
    final key = dlKey(rec.moshafId, sura);
    if (state.done.containsKey(key)) return;
    final cur = state.active[key];
    if (cur != null && cur.status == DlStatus.downloading) return;
    _intent.remove(key);
    _meta[key] = DownloadedItem(
      moshafId: rec.moshafId,
      sura: sura,
      bytes: 0,
      riwayaId: rec.riwaya.id,
      reciterName: rec.reciterName,
      moshafName: rec.moshafName,
      server: rec.server,
    );
    _setActive(key, DlProgress(DlStatus.downloading, cur?.received ?? 0, cur?.total ?? 0));
    await _run(rec, sura, key);
  }

  Future<void> _run(Recitation rec, int sura, String key) async {
    final root = await _dir();
    final folder = Directory('${root.path}/${rec.moshafId}');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    final part = File('${folder.path}/${_name(sura)}.mp3.part');
    final target = File('${folder.path}/${_name(sura)}.mp3');
    var received = part.existsSync() ? part.lengthSync() : 0;
    var total = 0;
    final client = http.Client();
    _clients[key] = client;
    IOSink? sink;
    try {
      final req = http.Request('GET', rec.audioUri(sura));
      if (received > 0) req.headers['range'] = 'bytes=$received-';
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200 && res.statusCode != 206) {
        throw HttpException('HTTP ${res.statusCode}');
      }
      final append = res.statusCode == 206 && received > 0;
      if (!append) received = 0; // el servidor ignoró el Range: se empieza de cero
      final len = res.contentLength;
      total = len == null ? 0 : received + len;
      sink = part.openWrite(mode: append ? FileMode.append : FileMode.write);
      var last = DateTime.now();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        if (now.difference(last).inMilliseconds > 150) {
          last = now;
          _setActive(key, DlProgress(DlStatus.downloading, received, total));
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (_intent[key] != null) throw const HttpException('Interrumpida');
      if (total > 0 && received != total) throw const HttpException('Descarga incompleta');
      if (target.existsSync()) target.deleteSync();
      part.renameSync(target.path);
      final item = DownloadedItem(
        moshafId: rec.moshafId,
        sura: sura,
        bytes: received,
        riwayaId: rec.riwaya.id,
        reciterName: rec.reciterName,
        moshafName: rec.moshafName,
        server: rec.server,
      );
      if (mounted) {
        final active = Map<String, DlProgress>.of(state.active)..remove(key);
        state = DownloadsState(active: active, done: {...state.done, key: item});
      }
      await _saveIndex();
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      final saved = part.existsSync() ? part.lengthSync() : 0;
      switch (_intent[key]) {
        case _Intent.pause:
          _setActive(key, DlProgress(DlStatus.paused, saved, total));
        case _Intent.cancel:
          if (part.existsSync()) part.deleteSync();
          _setActive(key, null);
        case null:
          _setActive(key, DlProgress(DlStatus.error, saved, total, 'No se pudo descargar'));
      }
    } finally {
      _clients.remove(key)?.close();
      _intent.remove(key);
      if (!state.active.containsKey(key)) _meta.remove(key);
    }
  }

  void pause(int moshafId, int sura) {
    final key = dlKey(moshafId, sura);
    if (!_clients.containsKey(key)) return;
    _intent[key] = _Intent.pause;
    _clients[key]?.close();
  }

  Future<void> cancel(int moshafId, int sura) async {
    final key = dlKey(moshafId, sura);
    if (_clients.containsKey(key)) {
      _intent[key] = _Intent.cancel;
      _clients[key]?.close();
      return;
    }
    // En pausa o con error: no hay conexión abierta, se borra el parcial directamente.
    final dir = await _dir();
    final part = File('${dir.path}/$moshafId/${_name(sura)}.mp3.part');
    if (part.existsSync()) part.deleteSync();
    _setActive(key, null);
  }

  /// Borra una sura descargada para liberar espacio.
  Future<void> remove(int moshafId, int sura) async {
    final key = dlKey(moshafId, sura);
    final dir = await _dir();
    final f = File('${dir.path}/$moshafId/${_name(sura)}.mp3');
    if (f.existsSync()) f.deleteSync();
    if (!mounted) return;
    state = DownloadsState(active: state.active, done: Map.of(state.done)..remove(key));
    await _saveIndex();
  }

  @override
  void dispose() {
    for (final c in _clients.values) {
      c.close();
    }
    super.dispose();
  }
}

final downloadsProvider =
    StateNotifierProvider<DownloadsNotifier, DownloadsState>((_) => DownloadsNotifier());
