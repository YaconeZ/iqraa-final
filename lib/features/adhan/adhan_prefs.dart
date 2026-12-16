import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/settings_provider.dart';
import 'muezzin_catalog.dart';

/// ¿Ya pasó el usuario por el menú inicial de elección de muezzin?
bool adhanSetupDone(SharedPreferences p) => p.getBool('adhan.setup_done') ?? false;

/// Preferencias de Adhan y notificaciones (persistentes). Los horarios, el método, la escuela
/// de Asr y la ubicación NO se duplican aquí: son los de `settingsProvider`.
class AdhanPrefs {
  final List<bool> adhanOn; // Fajr, Dhuhr, Asr, Maghrib, Isha
  final bool followUp; // «¿has rezado?» 10 min después
  final String muezzin; // id del Muezzin por defecto
  final bool perPrayer; // Muezzin distinto por oración
  final List<String> perPrayerMuezzin; // '' = el por defecto
  final String stream; // 'alarm' | 'media' | 'notification'

  const AdhanPrefs({
    this.adhanOn = const [true, true, true, true, true],
    this.followUp = true,
    this.muezzin = kDefaultMuezzin,
    this.perPrayer = false,
    this.perPrayerMuezzin = const ['', '', '', '', ''],
    this.stream = 'alarm',
  });

  String muezzinFor(int prayer) =>
      (perPrayer && perPrayerMuezzin[prayer].isNotEmpty) ? perPrayerMuezzin[prayer] : muezzin;

  /// Para detectar cambios que obligan a reprogramar.
  String get signature =>
      '${adhanOn.map((e) => e ? 1 : 0).join()}|$followUp|$muezzin|$perPrayer|${perPrayerMuezzin.join(',')}|$stream';

  AdhanPrefs copyWith({
    List<bool>? adhanOn,
    bool? followUp,
    String? muezzin,
    bool? perPrayer,
    List<String>? perPrayerMuezzin,
    String? stream,
  }) =>
      AdhanPrefs(
        adhanOn: adhanOn ?? this.adhanOn,
        followUp: followUp ?? this.followUp,
        muezzin: muezzin ?? this.muezzin,
        perPrayer: perPrayer ?? this.perPrayer,
        perPrayerMuezzin: perPrayerMuezzin ?? this.perPrayerMuezzin,
        stream: stream ?? this.stream,
      );
}

class AdhanPrefsNotifier extends StateNotifier<AdhanPrefs> {
  final SharedPreferences _p;
  AdhanPrefsNotifier(this._p) : super(_read(_p));

  static AdhanPrefs _read(SharedPreferences p) {
    final on = p.getStringList('adhan.on');
    final per = p.getStringList('adhan.per_m');
    final stream = p.getString('adhan.stream');
    final m = p.getString('adhan.muezzin');
    return AdhanPrefs(
      adhanOn: (on != null && on.length == 5) ? [for (final e in on) e == '1'] : const [true, true, true, true, true],
      followUp: p.getBool('adhan.follow') ?? true,
      muezzin: kMuezzins.any((e) => e.id == m) ? m! : kDefaultMuezzin,
      perPrayer: p.getBool('adhan.per') ?? false,
      perPrayerMuezzin: (per != null && per.length == 5) ? per : const ['', '', '', '', ''],
      stream: const ['alarm', 'media', 'notification'].contains(stream) ? stream! : 'alarm',
    );
  }

  void setAdhanOn(int prayer, bool v) {
    final list = [...state.adhanOn]..[prayer] = v;
    state = state.copyWith(adhanOn: list);
    _p.setStringList('adhan.on', [for (final e in list) e ? '1' : '0']);
  }

  void setFollowUp(bool v) {
    state = state.copyWith(followUp: v);
    _p.setBool('adhan.follow', v);
  }

  void setMuezzin(String id) {
    state = state.copyWith(muezzin: id);
    _p.setString('adhan.muezzin', id);
  }

  void setPerPrayer(bool v) {
    state = state.copyWith(perPrayer: v);
    _p.setBool('adhan.per', v);
  }

  void setPrayerMuezzin(int prayer, String id) {
    final list = [...state.perPrayerMuezzin]..[prayer] = id;
    state = state.copyWith(perPrayerMuezzin: list);
    _p.setStringList('adhan.per_m', list);
  }

  void setStream(String v) {
    state = state.copyWith(stream: v);
    _p.setString('adhan.stream', v);
  }
}

final adhanPrefsProvider =
    StateNotifierProvider<AdhanPrefsNotifier, AdhanPrefs>((ref) => AdhanPrefsNotifier(ref.read(prefsProvider)));
