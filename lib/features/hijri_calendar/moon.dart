import 'dart:math' as math;

/// Fase lunar por mes sinódico medio. Error típico < 0,5 día: válido para
/// visualizar, NO para decidir el inicio de un mes religioso.
class MoonInfo {
  final double ageDays;
  final double illumination; // 0..1
  final double phase; // 0 = nueva, 0.5 = llena
  MoonInfo(this.ageDays, this.illumination, this.phase);

  /// Índice de la imagen más cercana de la tira de ocho fases.
  /// El redondeo hace que la luna nueva ocupe también el final del ciclo.
  int get phaseIndex => ((phase * 8).round()) % 8;
}

const synodicMonth = 29.530588853;
final _refNewMoon = DateTime.utc(2000, 1, 6, 18, 14);

double _daysSinceRef(DateTime d) => d.toUtc().difference(_refNewMoon).inSeconds / 86400.0;

MoonInfo moonFor(DateTime date) {
  var age = _daysSinceRef(date) % synodicMonth;
  if (age < 0) age += synodicMonth;
  final phase = age / synodicMonth;
  return MoonInfo(age, (1 - math.cos(2 * math.pi * phase)) / 2, phase);
}

DateTime _at(double days) =>
    _refNewMoon.add(Duration(seconds: (days * 86400).round())).toLocal();

/// Próxima luna nueva (fracción 0) o llena (fracción 0.5) tras [from]. Aproximada.
DateTime nextMoonEvent(DateTime from, {required bool full}) {
  final offset = full ? 0.5 : 0.0;
  final n = ((_daysSinceRef(from) / synodicMonth) - offset).floor() + 1;
  return _at((n + offset) * synodicMonth);
}
