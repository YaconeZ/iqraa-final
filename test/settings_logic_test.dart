import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iqra/core/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('Idioma: elegir uno lo guarda y "Sistema" vuelve al del dispositivo', () async {
    final c = await _container();
    final n = c.read(settingsProvider.notifier);
    n.setLocale(const Locale('ar'));
    expect(c.read(settingsProvider).locale, const Locale('ar'));
    expect(c.read(prefsProvider).getString('lang'), 'ar');
    n.setLocale(null);
    expect(c.read(settingsProvider).locale, isNull);
    expect(c.read(prefsProvider).getString('lang'), isNull);
  });

  test('Ajustes con límites: minutos ±30, Hijri ±2, y persisten', () async {
    final c = await _container();
    final n = c.read(settingsProvider.notifier);
    n.setAdjust(0, 99);
    n.setAdjust(1, -99);
    n.setHijriAdjust(9);
    final s = c.read(settingsProvider);
    expect(s.adjust[0], 30);
    expect(s.adjust[1], -30);
    expect(s.hijriAdjust, 2);
    expect(c.read(prefsProvider).getStringList('adjust'), ['30', '-30', '0', '0', '0']);
  });

  test('Borrar datos restablece todos los ajustes', () async {
    final c = await _container();
    final n = c.read(settingsProvider.notifier);
    n.setOnboarding(name: 'A', regionName: 'B', regionNameAr: 'C', alpha2: 'ES', timezone: 'Europe/Madrid');
    n.setTextScale(1.3);
    expect(c.read(settingsProvider).onboarded, true);
    await n.resetAll();
    final s = c.read(settingsProvider);
    expect(s.onboarded, false);
    expect(s.textScale, 1.0);
    expect(c.read(prefsProvider).getKeys(), isEmpty);
  });
}
