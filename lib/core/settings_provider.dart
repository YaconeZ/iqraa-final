import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'hijri_service.dart';

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

class AppSettings {
  final Locale? locale; // null = idioma del dispositivo
  final CalculationMethod method;
  final Madhab madhab;
  final List<int> adjust; // minutos: fajr, dhuhr, asr, maghrib, isha
  final HijriMethod hijriMethod;
  final int hijriAdjust;
  final bool useManual;
  final double? manualLat, manualLng;
  final String manualName;
  final double textScale;
  final bool glass;
  final String userName;
  final String regionName;
  final String regionNameAr;
  final String regionAlpha2;
  final String regionTimezone;

  bool get onboarded => userName.isNotEmpty && regionTimezone.isNotEmpty;

  const AppSettings({
    this.locale,
    this.method = CalculationMethod.muslim_world_league,
    this.madhab = Madhab.shafi,
    this.adjust = const [0, 0, 0, 0, 0],
    this.hijriMethod = HijriMethod.ummAlQura,
    this.hijriAdjust = 0,
    this.useManual = false,
    this.manualLat,
    this.manualLng,
    this.manualName = '',
    this.textScale = 1.0,
    this.glass = true,
    this.userName = '',
    this.regionName = '',
    this.regionNameAr = '',
    this.regionAlpha2 = '',
    this.regionTimezone = '',
  });

  AppSettings copyWith({
    Locale? locale,
    bool clearLocale = false,
    CalculationMethod? method,
    Madhab? madhab,
    List<int>? adjust,
    HijriMethod? hijriMethod,
    int? hijriAdjust,
    bool? useManual,
    double? manualLat,
    double? manualLng,
    String? manualName,
    double? textScale,
    bool? glass,
    String? userName,
    String? regionName,
    String? regionNameAr,
    String? regionAlpha2,
    String? regionTimezone,
  }) =>
      AppSettings(
        locale: clearLocale ? null : (locale ?? this.locale),
        method: method ?? this.method,
        madhab: madhab ?? this.madhab,
        adjust: adjust ?? this.adjust,
        hijriMethod: hijriMethod ?? this.hijriMethod,
        hijriAdjust: hijriAdjust ?? this.hijriAdjust,
        useManual: useManual ?? this.useManual,
        manualLat: manualLat ?? this.manualLat,
        manualLng: manualLng ?? this.manualLng,
        manualName: manualName ?? this.manualName,
        textScale: textScale ?? this.textScale,
        glass: glass ?? this.glass,
        userName: userName ?? this.userName,
        regionName: regionName ?? this.regionName,
        regionNameAr: regionNameAr ?? this.regionNameAr,
        regionAlpha2: regionAlpha2 ?? this.regionAlpha2,
        regionTimezone: regionTimezone ?? this.regionTimezone,
      );
}

class SettingsNotifier extends StateNotifier<AppSettings> {
  final SharedPreferences _p;
  SettingsNotifier(this._p) : super(_read(_p));

  static AppSettings _read(SharedPreferences p) {
    final lang = p.getString('lang');
    final adj = p.getStringList('adjust')?.map(int.parse).toList();
    return AppSettings(
      locale: lang == null ? null : Locale(lang),
      method: CalculationMethod.values.firstWhere((m) => m.name == p.getString('method'),
          orElse: () => CalculationMethod.muslim_world_league),
      madhab: p.getString('madhab') == 'hanafi' ? Madhab.hanafi : Madhab.shafi,
      adjust: (adj != null && adj.length == 5) ? adj : const [0, 0, 0, 0, 0],
      hijriMethod: p.getString('hijriMethod') == 'civil' ? HijriMethod.civil : HijriMethod.ummAlQura,
      hijriAdjust: p.getInt('hijriAdjust') ?? 0,
      useManual: p.getBool('useManual') ?? false,
      manualLat: p.getDouble('manualLat'),
      manualLng: p.getDouble('manualLng'),
      manualName: p.getString('manualName') ?? '',
      textScale: p.getDouble('textScale') ?? 1.0,
      glass: p.getBool('glass') ?? true,
      userName: p.getString('userName') ?? '',
      regionName: p.getString('regionName') ?? '',
      regionNameAr: p.getString('regionNameAr') ?? '',
      regionAlpha2: p.getString('regionAlpha2') ?? '',
      regionTimezone: p.getString('regionTimezone') ?? '',
    );
  }

  /// `null` = seguir el idioma del dispositivo.
  void setLocale(Locale? l) {
    if (l == null) {
      state = state.copyWith(clearLocale: true);
      _p.remove('lang');
    } else {
      state = state.copyWith(locale: l);
      _p.setString('lang', l.languageCode);
    }
  }

  void setMethod(CalculationMethod m) {
    state = state.copyWith(method: m);
    _p.setString('method', m.name);
  }

  void setMadhab(Madhab m) {
    state = state.copyWith(madhab: m);
    _p.setString('madhab', m == Madhab.hanafi ? 'hanafi' : 'shafi');
  }

  void setAdjust(int index, int minutes) {
    final list = [...state.adjust]..[index] = minutes.clamp(-30, 30);
    state = state.copyWith(adjust: list);
    _p.setStringList('adjust', list.map((e) => '$e').toList());
  }

  void setHijriMethod(HijriMethod m) {
    state = state.copyWith(hijriMethod: m);
    _p.setString('hijriMethod', m == HijriMethod.civil ? 'civil' : 'umm');
  }

  void setHijriAdjust(int days) {
    final v = days.clamp(-2, 2);
    state = state.copyWith(hijriAdjust: v);
    _p.setInt('hijriAdjust', v);
  }

  void setUseManual(bool v) {
    state = state.copyWith(useManual: v);
    _p.setBool('useManual', v);
  }

  void setManual(String name, double lat, double lng) {
    state = state.copyWith(manualName: name, manualLat: lat, manualLng: lng);
    _p.setString('manualName', name);
    _p.setDouble('manualLat', lat);
    _p.setDouble('manualLng', lng);
  }

  void setTextScale(double v) {
    state = state.copyWith(textScale: v);
    _p.setDouble('textScale', v);
  }

  void setGlass(bool v) {
    state = state.copyWith(glass: v);
    _p.setBool('glass', v);
  }

  void setOnboarding({
    required String name,
    required String regionName,
    required String regionNameAr,
    required String alpha2,
    required String timezone,
  }) {
    state = state.copyWith(
        userName: name,
        regionName: regionName,
        regionNameAr: regionNameAr,
        regionAlpha2: alpha2,
        regionTimezone: timezone);
    _p.setString('userName', name);
    _p.setString('regionName', regionName);
    _p.setString('regionNameAr', regionNameAr);
    _p.setString('regionAlpha2', alpha2);
    _p.setString('regionTimezone', timezone);
  }

  Future<void> resetAll() async {
    await _p.clear();
    state = const AppSettings();
  }
}

final settingsProvider = StateNotifierProvider<SettingsNotifier, AppSettings>(
    (ref) => SettingsNotifier(ref.watch(prefsProvider)));

// Solo se recalcula si cambia el método o el ajuste Hijri (no con cualquier ajuste).
final hijriServiceProvider = Provider<HijriService>((ref) {
  final (method, adjust) =
      ref.watch(settingsProvider.select((s) => (s.hijriMethod, s.hijriAdjust)));
  return HijriService(method, adjust);
});
