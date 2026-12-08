import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/hijri_service.dart';
import '../../core/location_provider.dart';
import '../../core/prayer_service.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/glass_nav_bar.dart';
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';
import 'daily_story_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final geo = ref.watch(geoProvider);
    // El fondo (vídeo) lo dibuja el shell a pantalla completa; aquí solo el contenido.
    return geo.when(
      loading: () => const PageInsets(
        child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      ),
      error: (_, __) => PageInsets(
        child: LocationNeeded(onRetry: () => ref.invalidate(geoProvider)),
      ),
      data: (g) => _PrayerView(point: g),
    );
  }
}

/// Estado de error de ubicación compartido por Inicio y Qibla.
class LocationNeeded extends StatelessWidget {
  final VoidCallback onRetry;
  const LocationNeeded({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.locationNeeded, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: Text(t.allowLocation)),
            TextButton(
              onPressed: () async {
          await NativeNavGate.hold();
          if (context.mounted) context.push('/settings');
        },
              child: Text(t.enterLocationManually),
            ),
          ],
        ),
      ),
    );
  }
}

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

/// Pantalla de Inicio. Solo se reconstruye cuando cambian el día, la ubicación o los
/// ajustes relevantes; el segundero vive únicamente dentro de [_NextPrayerCard].
class _PrayerView extends ConsumerStatefulWidget {
  final GeoPoint point;
  const _PrayerView({required this.point});
  @override
  ConsumerState<_PrayerView> createState() => _PrayerViewState();
}

class _PrayerViewState extends ConsumerState<_PrayerView> {
  DateTime _day = _today();
  final ValueNotifier<Prayer> _next = ValueNotifier(Prayer.fajr);

  @override
  void dispose() {
    _next.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final lc = locale.toString();
    final userName = ref.watch(settingsProvider.select((s) => s.userName));
    final region = ref.watch(
      settingsProvider.select(
        (s) => locale.languageCode == 'ar' ? s.regionNameAr : s.regionName,
      ),
    );
    final hs = ref.watch(hijriServiceProvider);
    final schedule = ref.watch(scheduleProvider(PrayerKey(widget.point, _day)));

    final names = {
      Prayer.fajr: t.fajr,
      Prayer.dhuhr: t.dhuhr,
      Prayer.asr: t.asr,
      Prayer.maghrib: t.maghrib,
      Prayer.isha: t.isha,
    };
    final fmt = DateFormat.Hm(lc);
    final nf = NumberFormat('0', lc);
    final h = hs.fromGregorian(_day);
    final place =
        widget.point.name ??
        '${widget.point.lat.toStringAsFixed(2)}, ${widget.point.lng.toStringAsFixed(2)}';

    return ListView(
      padding: pagePadding(context),
      children: [
        if (userName.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              region.isEmpty
                  ? t.greeting(userName)
                  : '${t.greeting(userName)} · $region',
              style: const TextStyle(color: AppColors.text, fontSize: 20),
            ),
          ),
        const SizedBox(height: 12),
        _PrayerDashboardCard(
          schedule: schedule,
          names: names,
          fmt: fmt,
          nowFmt: DateFormat.Hm(lc),
          hijriDate:
              '${nf.format(h.d)} ${hijriMonthName(h.m, locale.languageCode)} ${nf.format(h.y)}',
          gregorianDate: DateFormat.yMMMMEEEEd(lc).format(_day),
          place: place,
          next: _next,
          onNewDay: () {
            if (mounted) setState(() => _day = _today());
          },
        ),
        const SizedBox(height: 16),
        DailyStoryCard(day: _day, languageCode: locale.languageCode),
      ],
    );
  }
}

/// Tarjeta del próximo rezo con cuenta atrás. El temporizador:
///  - solo corre si la pestaña es visible (TickerMode) y la app está en primer plano;
///  - solo reconstruye esta tarjeta, no la pantalla entera;
///  - no recalcula horarios: usa el [DaySchedule] ya calculado.
class _PrayerDashboardCard extends StatefulWidget {
  final DaySchedule schedule;
  final Map<Prayer, String> names;
  final DateFormat fmt;
  final DateFormat nowFmt;
  final String hijriDate;
  final String gregorianDate;
  final String place;
  final ValueNotifier<Prayer> next;
  final VoidCallback onNewDay;
  const _PrayerDashboardCard({
    required this.schedule,
    required this.names,
    required this.fmt,
    required this.nowFmt,
    required this.hijriDate,
    required this.gregorianDate,
    required this.place,
    required this.next,
    required this.onNewDay,
  });

  @override
  State<_PrayerDashboardCard> createState() => _PrayerDashboardCardState();
}

class _PrayerDashboardCardState extends State<_PrayerDashboardCard>
    with WidgetsBindingObserver {
  Timer? _timer;
  DateTime _now = DateTime.now();
  bool _visible = true, _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context); // false cuando la pestaña está oculta
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (_visible && _foreground) {
      if (_timer == null) {
        _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
        WidgetsBinding.instance.addPostFrameCallback((_) => _tick());
      }
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  ({Prayer next, DateTime nextTime, DateTime prevTime}) _compute(DateTime now) {
    final today = widget.schedule.today;
    final next = prayerOrder.firstWhere(
      (p) => today[p]!.isAfter(now),
      orElse: () => Prayer.fajr,
    );
    final nextTime =
        today[next]!.isAfter(now)
            ? today[next]!
            : widget.schedule.tomorrow[Prayer.fajr]!;
    var prev = widget.schedule.yesterday[Prayer.isha]!;
    for (final p in prayerOrder) {
      if (!today[p]!.isAfter(now)) prev = today[p]!;
    }
    return (next: next, nextTime: nextTime, prevTime: prev);
  }

  void _tick() {
    if (!mounted) return;
    final now = DateTime.now();
    final d = widget.schedule.day;
    if (now.year != d.year || now.month != d.month || now.day != d.day)
      widget.onNewDay();
    final c = _compute(now);
    if (widget.next.value != c.next) widget.next.value = c.next;
    setState(() => _now = now);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final c = _compute(_now);
    final remaining = c.nextTime.difference(_now);
    String two(int n) => n.toString().padLeft(2, '0');
    final countdown =
        '${two(remaining.inHours)}:${two(remaining.inMinutes % 60)}:${two(remaining.inSeconds % 60)}';
    final total = c.nextTime.difference(c.prevTime).inSeconds;
    final progress =
        total <= 0
            ? 0.0
            : (_now.difference(c.prevTime).inSeconds / total).clamp(0.0, 1.0);

    return AppCard(
      radius: 32,
      tint: const Color(0x22D9F1FF),
      // Mantener una sola superficie Liquid Glass nativa activa (la barra).
      // En algunos dispositivos ARM64, crear otra región nativa al volver a
      // Inicio puede cerrar la aplicación durante el cambio de rama.
      nativeGlass: false,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.gregorianDate,
                      style: const TextStyle(color: AppColors.text2),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.hijriDate,
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.place,
                      style: const TextStyle(
                        color: AppColors.text2,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Text(
                widget.nowFmt.format(_now),
                style: const TextStyle(
                  color: AppColors.text,
                  fontSize: 22,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            t.nextPrayer,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text2, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            widget.names[c.next]!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 27, color: AppColors.gold),
          ),
          const SizedBox(height: 2),
          Text(
            widget.fmt.format(c.nextTime),
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text2),
          ),
          const SizedBox(height: 8),
          Text(
            countdown,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.w300,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 10),
          LinearProgressIndicator(
            value: progress,
            color: AppColors.gold,
            backgroundColor: AppColors.divider,
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.divider.withOpacity(0.55)),
          const SizedBox(height: 7),
          for (var i = 0; i < prayerOrder.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.names[prayerOrder[i]]!,
                      style: TextStyle(
                        color:
                            prayerOrder[i] == c.next
                                ? AppColors.gold
                                : AppColors.text,
                        fontWeight:
                            prayerOrder[i] == c.next
                                ? FontWeight.w600
                                : FontWeight.normal,
                      ),
                    ),
                  ),
                  Text(
                    widget.fmt.format(widget.schedule.today[prayerOrder[i]]!),
                    style: TextStyle(
                      color:
                          prayerOrder[i] == c.next
                              ? AppColors.gold
                              : AppColors.text2,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
