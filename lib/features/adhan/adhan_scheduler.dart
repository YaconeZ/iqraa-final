import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/habits/habit_models.dart';
import '../../core/habits/habit_strings.dart';
import '../../core/habits/habits_provider.dart';
import '../../core/location_provider.dart';
import '../../core/prayer_service.dart';
import '../../core/settings_provider.dart';
import '../flower/flower_provider.dart';
import 'adhan_bridge.dart';
import 'adhan_prefs.dart';
import 'muezzin_catalog.dart';
import 'muezzin_store.dart';

/// Días que se programan por adelantado. Las alarmas las ejecuta Android aunque la app esté
/// cerrada; los horarios se recalculan cada vez que se abre la app y al cambiar cualquier ajuste.
/// Si pasan más de [kScheduleDays] días sin abrirla, Android se queda sin avisos que ejecutar.
const int kScheduleDays = 14;

/// Identificador estable de una alarma (día + oración + tipo). Mismo id = misma alarma: evita duplicados.
int alarmIdFor(DateTime day, int prayer, {required bool check}) {
  final epochDay = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ 86400000;
  return epochDay * 10 + prayer * 2 + (check ? 1 : 0);
}

String languageOf(AppSettings s) {
  final code = s.locale?.languageCode ?? ui.PlatformDispatcher.instance.locale.languageCode;
  return code == 'ar' ? 'ar' : 'es';
}

/// Construye las alarmas de los próximos días. Función pura sobre los datos (sin E/S).
List<Map<String, Object?>> buildAlarms({
  required GeoPoint point,
  required AppSettings settings,
  required AdhanPrefs prefs,
  required String? Function(String muezzinId, bool fajr) localPath,
  required DateTime now,
  int days = kScheduleDays,
  TrackingConfig tracking = kTrackingConfig,
}) {
  final hs = HabitStrings.forLanguage(languageOf(settings));
  final today = DateTime(now.year, now.month, now.day);
  final out = <Map<String, Object?>>[];

  String sourceFor(int prayer) {
    final id = prefs.muezzinFor(prayer);
    final local = localPath(id, prayer == 0); // Fajr usa su propia versión si existe
    if (local != null) return 'file:$local';
    final url = kMuezzinUrls[id] ?? '';
    return url.isNotEmpty ? 'url:$url' : '';
  }

  for (var d = 0; d < days; d++) {
    final day = addDays(today, d);
    final times = prayerTimesFor(point, DateTime(day.year, day.month, day.day, 12), settings);
    for (var i = 0; i < 5; i++) {
      final t = times[prayerOrder[i]]!;
      final name = hs.prayerName(i);
      final common = <String, Object?>{
        'prayer': i,
        'day': dateKey(day),
        'scheduledAt': t.millisecondsSinceEpoch,
        'sub': name,
        'subAr': '', // el árabe solo se muestra si el idioma elegido es el árabe (ya va en 'sub')
        'yes': hs.actionYes,
        'notYet': hs.actionNotYet,
        'stop': hs.adhanStop,
        'channelAdhan': hs.channelAdhan,
        'channelFollow': hs.channelFollow,
        'channelTime': hs.channelPrayerTime,
        'stream': prefs.stream,
      };
      if (prefs.adhanOn[i] && t.isAfter(now)) {
        out.add({
          ...common,
          'id': alarmIdFor(day, i, check: false),
          'kind': 'adhan',
          'at': t.millisecondsSinceEpoch,
          'title': hs.adhanTitle(name),
          'text': hs.adhanText,
          'source': sourceFor(i),
        });
      }
      final followAt = t.add(Duration(minutes: tracking.followUpDelayMinutes));
      if (prefs.followUp && followAt.isAfter(now)) {
        out.add({
          ...common,
          'id': alarmIdFor(day, i, check: true),
          'kind': 'check',
          'at': followAt.millisecondsSinceEpoch,
          'title': hs.followTitle,
          'text': hs.followBody,
          'source': '',
        });
      }
    }
  }
  return out;
}

GeoPoint? lastKnownPoint(SharedPreferences p) {
  final lat = p.getDouble('adhan.lat'), lng = p.getDouble('adhan.lng');
  return (lat != null && lng != null) ? GeoPoint(lat, lng, p.getString('adhan.place')) : null;
}

/// Horarios de hoy (oración 0-4) con la ubicación actual o, si aún no hay, la última conocida.
final todayTimesProvider = Provider<Map<int, DateTime>?>((ref) {
  final s = ref.watch(settingsProvider);
  final p = ref.watch(geoProvider).valueOrNull ?? lastKnownPoint(ref.read(prefsProvider));
  if (p == null) return null;
  final now = DateTime.now();
  final m = prayerTimesFor(p, DateTime(now.year, now.month, now.day, 12), s);
  return {for (var i = 0; i < 5; i++) i: m[prayerOrder[i]]!};
});

/// Amanecer y atardecer de hoy (o null si aún no se conoce la ubicación).
final sunTimesProvider = Provider<({DateTime sunrise, DateTime sunset})?>((ref) {
  final s = ref.watch(settingsProvider);
  final p = ref.watch(geoProvider).valueOrNull ?? lastKnownPoint(ref.read(prefsProvider));
  if (p == null) return null;
  final now = DateTime.now();
  try {
    return sunTimesFor(p, DateTime(now.year, now.month, now.day, 12), s);
  } catch (_) {
    return null;
  }
});

class AdhanScheduler {
  final Ref _ref;
  AdhanScheduler(this._ref);
  Future<int>? _running;

  /// Punto desde el que calcular: manual si está elegido; si no, GPS actual, y si no hay GPS,
  /// la última ubicación usada (los horarios se calculan en el teléfono, sin Internet).
  Future<GeoPoint?> _resolvePoint(AppSettings s, SharedPreferences p) async {
    if (s.useManual && s.manualLat != null && s.manualLng != null) {
      return GeoPoint(s.manualLat!, s.manualLng!, s.manualName.isEmpty ? null : s.manualName);
    }
    try {
      if (await Geolocator.isLocationServiceEnabled()) {
        var perm = await Geolocator.checkPermission();
        // AdhanHost puede arrancar antes de construir una pantalla que use
        // geoProvider; pedimos aquí el permiso para no dejar cero alarmas.
        if (perm == LocationPermission.denied) {
          perm = await Geolocator.requestPermission();
        }
        if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
          // Ahorro de batería: una posición de hace menos de 2 h sirve (los horarios cambian poco
          // en kilómetros); solo si no la hay se enciende el GPS.
          Position? pos = await Geolocator.getLastKnownPosition();
          final DateTime? ts = pos?.timestamp;
          final fresh = ts != null && DateTime.now().difference(ts) < const Duration(hours: 2);
          if (!fresh) {
            try {
              pos = await Geolocator.getCurrentPosition(
                  desiredAccuracy: LocationAccuracy.low, timeLimit: const Duration(seconds: 8));
            } catch (_) {/* se usa la última conocida, si hay */}
          }
          if (pos != null) return GeoPoint(pos.latitude, pos.longitude);
        }
      }
    } catch (_) {}
    return lastKnownPoint(p);
  }

  /// Recalcula y reprograma. Sin `force`, no hace nada si no cambió nada relevante.
  Future<int> sync({bool force = false}) {
    final running = _running;
    if (running == null) return _start(force);
    if (!force) return running;
    return running.then((_) => _start(true)); // un cambio de ajustes nunca se pierde por una sincronización en curso
  }

  Future<int> _start(bool force) {
    late final Future<int> f;
    f = _sync(force).whenComplete(() {
      if (identical(_running, f)) _running = null;
    });
    _running = f;
    return f;
  }

  Future<int> _sync(bool force) async {
    final bridge = _ref.read(adhanBridgeProvider);
    if (!bridge.supported) return 0;
    final s = _ref.read(settingsProvider);
    if (!s.onboarded) return 0;
    final p = _ref.read(prefsProvider);
    // Al volver a la app no se recalcula todo cada vez: si se sincronizó hace poco, no se hace nada.
    final recent = DateTime.now().millisecondsSinceEpoch - (p.getInt('adhan.sync_at') ?? 0) < 15 * 60 * 1000;
    if (!force && recent && p.getString('adhan.sig') != null) return p.getInt('adhan.count') ?? 0;
    final point = await _resolvePoint(s, p);
    if (point == null) return 0;
    final prefs = _ref.read(adhanPrefsProvider);
    final store = _ref.read(muezzinStoreProvider);
    final now = DateTime.now();

    // Firma de todo lo que influye en las alarmas (incluye la zona horaria y el día).
    final sig = [
      s.method.name,
      s.madhab.name,
      s.adjust.join(','),
      (point.lat * 10).round(), // ~11 km: un desplazamiento real a otra zona reprograma
      (point.lng * 10).round(),
      now.timeZoneOffset.inMinutes,
      now.timeZoneName,
      languageOf(s),
      prefs.signature,
      store.entries.map((e) => '${e.key}:${e.value.status == MzStatus.ready}:${e.value.fajrPath != null}').join(','),
      dateKey(now),
    ].join('|');
    final lastAt = p.getInt('adhan.sync_at') ?? 0;
    if (!force && sig == p.getString('adhan.sig') && now.millisecondsSinceEpoch - lastAt < 6 * 3600 * 1000) {
      return p.getInt('adhan.count') ?? 0;
    }

    final alarms = buildAlarms(
      point: point,
      settings: s,
      prefs: prefs,
      localPath: (id, fajr) {
        final s = store[id];
        if (s == null || s.status != MzStatus.ready) return null;
        return fajr ? (s.fajrPath ?? s.path) : s.path;
      },
      now: now,
    );
    final n = await bridge.schedule(alarms);
    await p.setString('adhan.sig', sig);
    await p.setInt('adhan.sync_at', now.millisecondsSinceEpoch);
    await p.setInt('adhan.count', n);
    await p.setDouble('adhan.lat', point.lat);
    await p.setDouble('adhan.lng', point.lng);
    return n;
  }

  /// Prueba de extremo a extremo (alarma → servicio de audio → notificación con botones):
  /// el Adhan suena en 10 s y a los 25 s llega «¿has rezado?». No se registra nada.
  Future<bool> testAdhan() async {
    final bridge = _ref.read(adhanBridgeProvider);
    if (!bridge.supported) return false;
    final s = _ref.read(settingsProvider);
    final prefs = _ref.read(adhanPrefsProvider);
    final store = _ref.read(muezzinStoreProvider);
    final hs = HabitStrings.forLanguage(languageOf(s));
    final now = DateTime.now();
    final id = prefs.muezzin;
    final local = store[id]?.status == MzStatus.ready ? store[id]!.path : null;
    final url = kMuezzinUrls[id] ?? '';
    final source = local != null ? 'file:$local' : (url.isNotEmpty ? 'url:$url' : '');
    Map<String, Object?> alarm(int alarmId, String kind, DateTime at, String title, String text) => {
          'id': alarmId,
          'at': at.millisecondsSinceEpoch,
          'kind': kind,
          'prayer': -1, // marca de prueba
          'day': dateKey(now),
          'scheduledAt': now.millisecondsSinceEpoch,
          'sub': hs.prayerName(0),
          'subAr': '',
          'title': title,
          'text': text,
          'source': kind == 'adhan' ? source : '',
          'stream': prefs.stream,
          'yes': hs.actionYes,
          'notYet': hs.actionNotYet,
          'stop': hs.adhanStop,
          'channelAdhan': hs.channelAdhan,
          'channelFollow': hs.channelFollow,
          'channelTime': hs.channelPrayerTime,
        };
    await bridge.scheduleTest([
      alarm(900001, 'adhan', now.add(const Duration(seconds: 10)), hs.adhanTitle(hs.prayerName(0)), hs.adhanText),
      alarm(900002, 'check', now.add(const Duration(seconds: 25)), hs.followTitle, hs.followBody),
    ]);
    return true;
  }

  /// Si el usuario responde desde la app, ya no hace falta preguntarle desde la notificación.
  Future<void> cancelFollowUp(String day, int prayer) =>
      _ref.read(adhanBridgeProvider).cancel(alarmIdFor(parseDateKey(day), prayer, check: true));

  /// Pasa al almacén único de hábitos las respuestas dadas desde las notificaciones.
  Future<void> drainEvents() async {
    final events = await _ref.read(adhanBridgeProvider).drainEvents();
    final habits = _ref.read(habitsProvider.notifier);
    for (final e in events) {
      if (((e['prayer'] as num?)?.toInt() ?? -1) < 0) continue; // respuestas a la prueba: no se registran
      try {
        await habits.answerPrayer(
          day: e['day'] as String,
          prayer: (e['prayer'] as num).toInt(),
          scheduledAtMs: (e['scheduledAt'] as num).toInt(),
          yes: e['answer'] == 'yes',
          nowMs: (e['answeredAt'] as num).toInt(),
          via: 'notification',
        );
      } catch (_) {/* un evento dañado no debe bloquear los demás */}
    }
  }
}

final adhanSchedulerProvider = Provider<AdhanScheduler>((ref) => AdhanScheduler(ref));

/// Demostración en curso (id del muezzin) y último error de reproducción.
final previewingProvider = StateProvider<String?>((ref) => null);
final previewErrorProvider = StateProvider<bool>((ref) => false);

/// Mantiene la programación al día: al abrir la app, al volver a ella y al cambiar ajustes
/// (ubicación, método, escuela, ajustes por oración, Muezzin, descargas, idioma).
class AdhanHost extends ConsumerStatefulWidget {
  final Widget child;
  const AdhanHost({super.key, required this.child});

  @override
  ConsumerState<AdhanHost> createState() => _AdhanHostState();
}

class _AdhanHostState extends ConsumerState<AdhanHost> with WidgetsBindingObserver {
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _boot());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _boot() async {
    final bridge = ref.read(adhanBridgeProvider);
    bridge.setHandler(
      onEvents: () => ref.read(adhanSchedulerProvider).drainEvents(),
      onPreview: (playing, error) {
        if (!mounted) return;
        if (!playing) ref.read(previewingProvider.notifier).state = null;
        if (error) ref.read(previewErrorProvider.notifier).state = true;
      },
    );
    final sched = ref.read(adhanSchedulerProvider);
    await sched.drainEvents();
    unawaited(Future<void>.delayed(const Duration(seconds: 3), () {
      if (mounted) sched.sync();
    }));
    await _askNotificationsOnce();
  }

  /// Android 13+: pide el permiso de notificaciones una sola vez (se puede cambiar en Ajustes).
  Future<void> _askNotificationsOnce() async {
    final bridge = ref.read(adhanBridgeProvider);
    final p = ref.read(prefsProvider);
    if (!bridge.supported || !ref.read(settingsProvider).onboarded || (p.getBool('adhan.perm_asked') ?? false)) return;
    await p.setBool('adhan.perm_asked', true);
    try {
      if (!await Permission.notification.isGranted) await Permission.notification.request();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final sched = ref.read(adhanSchedulerProvider);
      sched.drainEvents().then((_) => sched.sync());
      ref.invalidate(flowerViewProvider); // por si cambió el día
    }
  }

  void _resync() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) ref.read(adhanSchedulerProvider).sync(force: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(
      settingsProvider.select((s) => (s.method, s.madhab, s.adjust.join(','), s.useManual, s.manualLat, s.manualLng, s.locale, s.onboarded)),
      (_, __) => _resync(),
    );
    ref.listen(adhanPrefsProvider.select((p) => p.signature), (_, __) => _resync());
    ref.listen(
      muezzinStoreProvider.select((m) => m.entries.map((e) => '${e.key}:${e.value.status == MzStatus.ready}:${e.value.fajrPath != null}').join(',')),
      (_, __) => _resync(),
    );
    return widget.child;
  }
}
