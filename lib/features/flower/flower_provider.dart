import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/habits/habit_models.dart';
import '../../core/habits/habits_provider.dart';
import '../../core/settings_provider.dart';
import 'flower_engine.dart';
import 'flower_identity.dart';

const _stateKey = 'flower.state';
const _introKey = 'flower.intro_seen';
const _shownGrowthKey = 'flower.shown_growth';
const _shownVitalityKey = 'flower.shown_vitality';

/// Estado visible de la flor. Se recalcula cuando cambia el almacén de hábitos
/// (oración confirmada, página leída) o al invalidarlo (cambio de día / volver a la app).
/// El estado cerrado se guarda; el provisional de hoy se calcula siempre al vuelo.
final flowerViewProvider = Provider<FlowerView>((ref) {
  ref.watch(habitsProvider);
  final prefs = ref.read(prefsProvider);
  final habits = ref.read(habitsProvider.notifier);
  final today = DateTime.now();

  FlowerState? saved;
  final raw = prefs.getString(_stateKey);
  if (raw != null) {
    try {
      saved = FlowerState.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      saved = null; // dañado: se reinicia desde los registros, que no se pierden
    }
  }
  final days = habits.allDays;
  final first = days.isEmpty ? today : parseDateKey(days.first);
  final snapshot = saved ?? FlowerState.fresh(first.isBefore(today) ? first : today);
  final settled = settle(snapshot, today, habits.day);
  if (saved == null || !identical(settled, snapshot)) {
    prefs.setString(_stateKey, jsonEncode(settled.toJson()));
  }
  return viewOf(settled, habits.day(dateKey(today)));
});

/// ¿Ya vio el usuario la explicación de la semilla?
final flowerIntroSeenProvider = StateProvider<bool>((ref) => ref.read(prefsProvider).getBool(_introKey) ?? false);

Future<void> markFlowerIntroSeen(WidgetRef ref) async {
  ref.read(flowerIntroSeenProvider.notifier).state = true;
  await ref.read(prefsProvider).setBool(_introKey, true);
}

/// Último estado mostrado en pantalla: permite animar el crecimiento ocurrido desde la
/// última visita sin que la flor "vuelva a empezar" al reabrir la app.
(double, double)? readShown(WidgetRef ref) {
  final p = ref.read(prefsProvider);
  final g = p.getDouble(_shownGrowthKey), v = p.getDouble(_shownVitalityKey);
  return (g == null || v == null) ? null : (g, v);
}

Future<void> writeShown(WidgetRef ref, double growth, double vitality) async {
  final p = ref.read(prefsProvider);
  await p.setDouble(_shownGrowthKey, growth);
  await p.setDouble(_shownVitalityKey, vitality);
}

/// Registro LOCAL de identidades: solo conoce las de este dispositivo.
/// Por eso aquí la unicidad NO es global: para que lo sea, hay que sustituirlo por un registro
/// en un servidor compartido entre cuentas (ver [IdentityRegistry]); la app aún no tiene cuentas.
class LocalIdentityRegistry implements IdentityRegistry {
  final SharedPreferences _p;
  LocalIdentityRegistry(this._p);
  static const _key = 'flower.registry';

  @override
  bool get isGlobal => false;

  @override
  Future<bool> isTaken(String key) async => (_p.getStringList(_key) ?? const []).contains(key);

  @override
  Future<bool> reserve(String key, String ownerId) async {
    final list = [...(_p.getStringList(_key) ?? const <String>[])];
    if (list.contains(key)) return true; // ya es de este propietario (aquí solo hay uno)
    list.add(key);
    await _p.setStringList(_key, list);
    return true;
  }
}

bool _validIdentity(FlowerIdentity i) =>
    i.colorIds.isNotEmpty &&
    i.colorIds.length <= 3 &&
    i.colorIds.every((id) => kFlowerPalette.any((c) => c.id == id)) &&
    isHarmonious(i.colorIds);

/// Identidad cromática de la flor: se crea UNA vez (armoniosa y no repetida en el registro),
/// se guarda y no cambia al reabrir la app. `flower.identity` guarda también su id persistente.
final flowerIdentityProvider = FutureProvider<FlowerIdentity>((ref) async {
  final p = ref.read(prefsProvider);
  final raw = p.getString('flower.identity');
  if (raw != null) {
    try {
      final saved = FlowerIdentity.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
      if (_validIdentity(saved)) return saved;
    } catch (_) {/* se regenera */}
  }
  final rnd = math.Random.secure();
  var owner = p.getString('flower.owner');
  if (owner == null) {
    owner = List.generate(16, (_) => rnd.nextInt(16).toRadixString(16)).join();
    await p.setString('flower.owner', owner);
  }
  final identity = await createUniqueIdentity(rnd, LocalIdentityRegistry(p), owner);
  await p.setString('flower.identity', jsonEncode({...identity.toJson(), 'id': identity.id, 'created': DateTime.now().millisecondsSinceEpoch}));
  return identity;
});
