import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../domain/mushaf.dart';
import '../domain/riwaya.dart';

dynamic _decode(String raw) => jsonDecode(raw);

/// Carga el Mushaf de una recitación (una sola vez por sesión) y registra su fuente
/// KFGQPC ANTES de devolverlo, para que las páginas se midan ya con la fuente real.
class MushafRepository {
  final Map<Riwaya, Future<MushafData>> _cache = {};
  static final Map<Riwaya, Future<void>> _fonts = {};

  Future<MushafData> load(Riwaya riwaya) {
    final f = _cache[riwaya] ??= _read(riwaya);
    f.then((_) {}, onError: (_) => _cache.remove(riwaya)); // un fallo no se queda en caché
    return f;
  }

  Future<MushafData> _read(Riwaya riwaya) async {
    final raw = await rootBundle.loadString(riwaya.asset);
    await ensureFont(riwaya);
    final json = await compute(_decode, raw);
    if (riwaya == Riwaya.warsh) {
      final namesRaw = await rootBundle.loadString('assets/quran/surah_names.json');
      final names = (jsonDecode(namesRaw) as List<dynamic>).cast<String>();
      return MushafData.fromWarshSourceJson(json as List<dynamic>, names: names);
    }
    return MushafData.fromJson(riwaya, json as Map<String, dynamic>);
  }

  static Future<void> ensureFont(Riwaya riwaya) => _fonts[riwaya] ??= () async {
        final loader = FontLoader(riwaya.fontFamily)..addFont(rootBundle.load(riwaya.fontAsset));
        await loader.load();
      }();
}

final mushafRepositoryProvider = Provider<MushafRepository>((_) => MushafRepository());

final mushafProvider = FutureProvider.family<MushafData, Riwaya>(
  (ref, riwaya) => ref.watch(mushafRepositoryProvider).load(riwaya),
);

/// Nombres de las 114 suras en Unicode estándar (de los encabezados de Hafs). Sirven para
/// listas, notificaciones y pantalla de bloqueo, donde no se carga la fuente KFGQPC.
final suraNamesProvider = FutureProvider<List<String>>((ref) async {
  final raw = await rootBundle.loadString('assets/quran/surah_names.json');
  return (jsonDecode(raw) as List<dynamic>).cast<String>();
});
