/// Modelos del seguimiento de hábitos: oraciones declaradas por el usuario y
/// páginas del Mushaf leídas. Una sola fuente de datos para el seguimiento, las
/// estadísticas futuras y la flor.
///
/// Importante: todo lo que se guarda es una DECLARACIÓN del usuario ("he rezado"),
/// no una verificación. La ausencia de respuesta es `unconfirmed`, nunca "no rezó".
library;

const List<String> kPrayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

/// Parámetros ajustables del seguimiento.
class TrackingConfig {
  /// Una confirmación dentro de este margen (desde la hora de la oración) es «puntual».
  final int punctualWindowMinutes;

  /// Minutos tras la hora de la oración en que llega la notificación de seguimiento.
  final int followUpDelayMinutes;

  /// Segundos que una página debe permanecer abierta en el lector para contar como leída
  /// (pasar páginas deprisa no suma).
  final int pageReadDwellSeconds;

  const TrackingConfig({
    this.punctualWindowMinutes = 60,
    this.followUpDelayMinutes = 10,
    this.pageReadDwellSeconds = 10,
  });
}

const TrackingConfig kTrackingConfig = TrackingConfig();

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// Suma días de calendario (seguro con cambios de hora de verano).
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

enum PrayerStatus {
  /// Sin respuesta. NO significa que no haya rezado.
  unconfirmed,

  /// El usuario respondió «Todavía no».
  notYet,

  /// Declaró haber rezado dentro del margen de puntualidad.
  onTime,

  /// Declaró haber rezado después (o tras haber dicho «Todavía no»).
  lateConfirmed;

  static PrayerStatus parse(String? s) =>
      PrayerStatus.values.firstWhere((e) => e.name == s, orElse: () => PrayerStatus.unconfirmed);

  bool get isConfirmed => this == onTime || this == lateConfirmed;
}

class PrayerEvent {
  final int atMs;
  final bool yes; // true = «Sí, he rezado»; false = «Todavía no»
  final String via; // 'notification' | 'app'
  const PrayerEvent(this.atMs, this.yes, this.via);

  Map<String, dynamic> toJson() => {'t': atMs, 'y': yes, 'v': via};
  factory PrayerEvent.fromJson(Map<String, dynamic> j) =>
      PrayerEvent(j['t'] as int, j['y'] as bool, (j['v'] as String?) ?? 'app');
}

class PrayerRecord {
  final int prayer; // 0..4 (fajr..isha)
  final int scheduledAtMs; // hora de la oración (epoch ms)
  final PrayerStatus status;
  final int? confirmedAtMs; // solo si está confirmada
  final List<PrayerEvent> events; // historial de respuestas de esta oración

  const PrayerRecord({
    required this.prayer,
    required this.scheduledAtMs,
    required this.status,
    this.confirmedAtMs,
    this.events = const [],
  });

  Map<String, dynamic> toJson() => {
        'p': prayer,
        'at': scheduledAtMs,
        's': status.name,
        if (confirmedAtMs != null) 'c': confirmedAtMs,
        'e': [for (final e in events) e.toJson()],
      };

  factory PrayerRecord.fromJson(Map<String, dynamic> j) => PrayerRecord(
        prayer: j['p'] as int,
        scheduledAtMs: j['at'] as int,
        status: PrayerStatus.parse(j['s'] as String?),
        confirmedAtMs: j['c'] as int?,
        events: [
          for (final e in (j['e'] as List? ?? const [])) PrayerEvent.fromJson(Map<String, dynamic>.from(e as Map)),
        ],
      );

  /// Aplica una respuesta del usuario. Función pura (se prueba sin Flutter).
  ///
  /// - «Sí» dentro del margen y sin «Todavía no» previo → `onTime`.
  /// - «Sí» fuera del margen, o tras un «Todavía no» → `lateConfirmed` (se diferencia de la puntual).
  /// - Una oración ya confirmada no se degrada ni se confirma dos veces.
  /// - «Todavía no» no otorga puntos y se puede confirmar después.
  static PrayerRecord apply(
    PrayerRecord? prev, {
    required int prayer,
    required int scheduledAtMs,
    required bool yes,
    required int nowMs,
    String via = 'app',
    TrackingConfig cfg = kTrackingConfig,
  }) {
    final base = prev ??
        PrayerRecord(prayer: prayer, scheduledAtMs: scheduledAtMs, status: PrayerStatus.unconfirmed);
    // Evita duplicados (la misma acción entregada dos veces).
    if (base.events.any((e) => e.atMs == nowMs && e.yes == yes)) return base;
    final events = [...base.events, PrayerEvent(nowMs, yes, via)];
    if (base.status.isConfirmed) {
      return PrayerRecord(
        prayer: base.prayer,
        scheduledAtMs: base.scheduledAtMs,
        status: base.status,
        confirmedAtMs: base.confirmedAtMs,
        events: events,
      );
    }
    if (!yes) {
      return PrayerRecord(
        prayer: base.prayer,
        scheduledAtMs: base.scheduledAtMs,
        status: PrayerStatus.notYet,
        events: events,
      );
    }
    final hadNotYet = base.status == PrayerStatus.notYet;
    final within = nowMs - base.scheduledAtMs <= cfg.punctualWindowMinutes * 60000;
    return PrayerRecord(
      prayer: base.prayer,
      scheduledAtMs: base.scheduledAtMs,
      status: (!hadNotYet && within) ? PrayerStatus.onTime : PrayerStatus.lateConfirmed,
      confirmedAtMs: nowMs,
      events: events,
    );
  }
}

/// Todo lo registrado en un día de calendario.
class DayLog {
  final String dateKey;
  final Map<int, PrayerRecord> prayers;

  /// Páginas del Mushaf leídas ese día, sin repetir: 'hafs:5', 'warsh:312'…
  final Set<String> pages;

  const DayLog(this.dateKey, {this.prayers = const {}, this.pages = const {}});

  PrayerStatus statusOf(int prayer) => prayers[prayer]?.status ?? PrayerStatus.unconfirmed;
  int get pagesRead => pages.length;
  bool get hasActivity => pages.isNotEmpty || prayers.values.any((r) => r.status != PrayerStatus.unconfirmed);
  int count(PrayerStatus s) => prayers.values.where((r) => r.status == s).length;

  DayLog copyWith({Map<int, PrayerRecord>? prayers, Set<String>? pages}) =>
      DayLog(dateKey, prayers: prayers ?? this.prayers, pages: pages ?? this.pages);

  Map<String, dynamic> toJson() => {
        'd': dateKey,
        'pr': {for (final e in prayers.entries) '${e.key}': e.value.toJson()},
        'pg': pages.toList()..sort(),
      };

  factory DayLog.fromJson(Map<String, dynamic> j) => DayLog(
        j['d'] as String,
        prayers: {
          for (final e in (j['pr'] as Map? ?? const {}).entries)
            int.parse(e.key as String): PrayerRecord.fromJson(Map<String, dynamic>.from(e.value as Map)),
        },
        pages: {for (final p in (j['pg'] as List? ?? const [])) p as String},
      );
}
