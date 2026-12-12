import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../settings_provider.dart';
import 'habit_models.dart';

/// Almacén ÚNICO de hábitos (oraciones declaradas y páginas del Mushaf leídas).
///
/// - Un registro por día (`habits.day.<aaaa-mm-dd>`) más un índice de días: estructura
///   persistente y ampliable para estadísticas diarias, semanales y mensuales.
/// - El estado es un contador de revisión: los widgets/providers que lo observan se
///   recalculan cuando algo cambia (oración confirmada, página leída…).
/// - "Borrar datos locales" (`prefs.clear()`) lo borra todo, como el resto de la app.
class HabitsNotifier extends StateNotifier<int> {
  final SharedPreferences _p;
  HabitsNotifier(this._p) : super(0);

  static const _daysKey = 'habits.days';
  static String _key(String day) => 'habits.day.$day';

  DayLog day(String key) {
    final raw = _p.getString(_key(key));
    if (raw == null) return DayLog(key);
    try {
      return DayLog.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
    } catch (_) {
      return DayLog(key); // registro dañado: se ignora en lugar de romper la app
    }
  }

  /// Días con algún registro, ordenados.
  List<String> get allDays => _p.getStringList(_daysKey) ?? const [];

  Future<void> _save(DayLog d) async {
    await _p.setString(_key(d.dateKey), jsonEncode(d.toJson()));
    final days = [...allDays];
    if (!days.contains(d.dateKey)) {
      days
        ..add(d.dateKey)
        ..sort();
      await _p.setStringList(_daysKey, days);
    }
    state = state + 1;
  }

  /// Registra la respuesta del usuario a «¿has rezado?» (desde la notificación o la app).
  Future<PrayerRecord> answerPrayer({
    required String day,
    required int prayer,
    required int scheduledAtMs,
    required bool yes,
    required int nowMs,
    String via = 'app',
  }) async {
    final log = this.day(day);
    final record = PrayerRecord.apply(
      log.prayers[prayer],
      prayer: prayer,
      scheduledAtMs: scheduledAtMs,
      yes: yes,
      nowMs: nowMs,
      via: via,
    );
    await _save(log.copyWith(prayers: {...log.prayers, prayer: record}));
    return record;
  }

  /// Marca una página del Mushaf como leída hoy. Devuelve true si era nueva ese día.
  /// Este es el único contador de páginas leídas; la flor lo consulta, no tiene otro.
  Future<bool> markPageRead(String riwayaId, int page, {DateTime? now}) async {
    final key = dateKey(now ?? DateTime.now());
    final log = day(key);
    final id = '$riwayaId:$page';
    if (log.pages.contains(id)) return false;
    await _save(log.copyWith(pages: {...log.pages, id}));
    return true;
  }
}

final habitsProvider =
    StateNotifierProvider<HabitsNotifier, int>((ref) => HabitsNotifier(ref.read(prefsProvider)));
