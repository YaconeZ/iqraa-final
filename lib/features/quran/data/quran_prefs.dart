import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/settings_provider.dart';
import '../domain/riwaya.dart';

/// Recitación elegida (Warsh o Hafs). `null` hasta que el usuario elige por
/// primera vez; después se guarda y no se vuelve a preguntar.
class QuranRiwayaNotifier extends StateNotifier<Riwaya?> {
  static const prefKey = 'quran.riwaya';
  final SharedPreferences _p;

  QuranRiwayaNotifier(SharedPreferences p)
      : _p = p,
        super(Riwaya.fromId(p.getString(prefKey)));

  /// Elegir o cambiar la recitación. Todo lo que dependa de ella (los tres modos,
  /// recitadores, posición) observa este provider y se reconstruye solo.
  Future<void> select(Riwaya riwaya) async {
    if (state == riwaya) return;
    state = riwaya;
    await _p.setString(prefKey, riwaya.id);
  }
}

final quranRiwayaProvider = StateNotifierProvider<QuranRiwayaNotifier, Riwaya?>(
  (ref) => QuranRiwayaNotifier(ref.read(prefsProvider)),
);

class BoolPrefNotifier extends StateNotifier<bool> {
  final SharedPreferences _p;
  final String _key;
  BoolPrefNotifier(SharedPreferences p, String key, bool fallback)
      : _p = p,
        _key = key,
        super(p.getBool(key) ?? fallback);

  Future<void> set(bool v) async {
    state = v;
    await _p.setBool(_key, v);
  }
}

/// Mushaf en modo noche (por defecto sí, como el resto de la app).
final mushafNightProvider = StateNotifierProvider<BoolPrefNotifier, bool>(
  (ref) => BoolPrefNotifier(ref.read(prefsProvider), 'quran.night', true),
);

/// Recitador elegido para cada riwaya (id del moshaf de MP3Quran); `null` = el primero de la lista.
class MoshafSelection extends StateNotifier<int?> {
  final SharedPreferences _p;
  final String _key;
  MoshafSelection(SharedPreferences p, Riwaya r)
      : _p = p,
        _key = 'quran.reciter.${r.id}',
        super(p.getInt('quran.reciter.${r.id}'));

  Future<void> select(int moshafId) async {
    state = moshafId;
    await _p.setInt(_key, moshafId);
  }
}

final selectedMoshafProvider = StateNotifierProvider.family<MoshafSelection, int?, Riwaya>(
  (ref, riwaya) => MoshafSelection(ref.read(prefsProvider), riwaya),
);

String lastPageKey(Riwaya r) => 'quran.page.${r.id}';

/// Página marcada explícitamente por el usuario para volver a ella en Visual/Audiovisual.
String savedPageKey(Riwaya r) => 'quran.saved_page.${r.id}';
