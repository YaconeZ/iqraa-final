import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/hijri_service.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../l10n/app_localizations.dart';
import 'moon.dart';

String eventName(AppLocalizations t, String key) => switch (key) {
      'newYear' => t.evNewYear,
      'ashura' => t.evAshura,
      'mawlid' => t.evMawlid,
      'ramadan' => t.evRamadan,
      'laylat' => t.evLaylat,
      'eidFitr' => t.evEidFitr,
      'arafah' => t.evArafah,
      'eidAdha' => t.evEidAdha,
      _ => key,
    };

const _moonPhaseAssetNames = [
  'new_moon',
  'waxing_crescent',
  'first_quarter',
  'waxing_gibbous',
  'full_moon',
  'waning_gibbous',
  'last_quarter',
  'waning_crescent',
];

/// Colores intencionados del calendario: gregoriano azul y hégira dorado.
class _CalendarColors {
  static const blue = Color(0xFF8ED8FF);
  static const blueBright = Color(0xFFD8F4FF);
  static const gold = Color(0xFFFFC857);
  static const goldBright = Color(0xFFFFE8A3);
  static const ramadan = Color(0xFFFFB84D);
  static const event = Color(0xFFFFE08A);
}

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _selected;
  late DateTime _displayedMonth;
  bool _monthChangeInProgress = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selected = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    if (!mounted || _monthChangeInProgress || delta == 0) return;
    _monthChangeInProgress = true;
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
    Future<void>.delayed(const Duration(milliseconds: 340), () {
      if (mounted) setState(() => _monthChangeInProgress = false);
    });
  }

  void _select(DateTime date) {
    if (!mounted) return;
    setState(() {
      _monthChangeInProgress = false;
      final selectedMonth = DateTime(date.year, date.month);
      _selected = date;
      _displayedMonth = selectedMonth;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final hs = ref.watch(hijriServiceProvider);
    final locale = Localizations.localeOf(context);
    final lc = locale.toString();
    final nf = NumberFormat('0', lc);
    final moon = moonFor(_selected);
    final selectedHijri = hs.fromGregorian(_selected);
    final safeTop = MediaQuery.paddingOf(context).top + 12;

    return Stack(
      children: [
        Positioned(
          top: safeTop - 14,
          left: 0,
          right: 0,
          height: 190,
          child: IgnorePointer(child: _FixedMoonBackdrop(moon: moon)),
        ),
        ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            safeTop + 84,
            16,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          children: [
            _CalendarGlassPanel(
              month: _displayedMonth,
              selected: _selected,
              hs: hs,
              locale: locale,
              nf: nf,
              t: t,
              onPrevious: () => _shiftMonth(-1),
              onNext: () => _shiftMonth(1),
              onSwipe: (delta) => _shiftMonth(delta),
              onSelect: _select,
            ),
            const SizedBox(height: 8),
            GlassSurface(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: _SelectedDay(
                selected: _selected,
                hijri: selectedHijri,
                locale: locale,
                t: t,
                nf: nf,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t.calendarNote,
              style: const TextStyle(color: AppColors.text2, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }
}

/// Panel mensual basado en la misma LiquidGlassView nativa que la barra.
class _CalendarGlassPanel extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final HijriService hs;
  final Locale locale;
  final NumberFormat nf;
  final AppLocalizations t;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<int> onSwipe;
  final ValueChanged<DateTime> onSelect;

  const _CalendarGlassPanel({
    required this.month,
    required this.selected,
    required this.hs,
    required this.locale,
    required this.nf,
    required this.t,
    required this.onPrevious,
    required this.onNext,
    required this.onSwipe,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 80) return;
        onSwipe(velocity < 0 ? 1 : -1);
      },
      child: Column(
        children: [
          GlassSurface(
            radius: 28,
            child: _CalendarHeader(
              month: month,
              hs: hs,
              locale: locale,
              onPrevious: onPrevious,
              onNext: onNext,
            ),
          ),
          const SizedBox(height: 8),
          GlassSurface(
            radius: 24,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
              child: _CalendarGrid(
                key: ValueKey('${month.year}-${month.month}'),
                month: month,
                selected: selected,
                hs: hs,
                locale: locale,
                nf: nf,
                onSelect: onSelect,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarHeader extends StatelessWidget {
  final DateTime month;
  final HijriService hs;
  final Locale locale;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _CalendarHeader({
    required this.month,
    required this.hs,
    required this.locale,
    required this.onPrevious,
    required this.onNext,
  });

  static String _cap(String v) =>
      v.isEmpty ? v : v[0].toUpperCase() + v.substring(1);

  /// Un mes gregoriano abarca casi siempre dos meses Hijri: se muestran ambos.
  static String _hijriMonths(HDate a, HDate b, String lang) {
    final first = hijriMonthName(a.m, lang);
    final last = hijriMonthName(b.m, lang);
    return a.m == b.m ? first : '$first – $last';
  }

  @override
  Widget build(BuildContext context) {
    final appLang = locale.languageCode;
    // Derecha: idioma de la app; si la app está en árabe, el otro idioma disponible.
    final sideLang = appLang == 'ar' ? 'es' : appLang;

    final first = hs.fromGregorian(DateTime(month.year, month.month, 1));
    final last = hs.fromGregorian(
      DateTime(month.year, month.month, DateUtils.getDaysInMonth(month.year, month.month)),
    );
    final arNum = NumberFormat('0', 'ar');
    final hijriYear = first.y == last.y
        ? arNum.format(first.y)
        : '${arNum.format(first.y)}–${arNum.format(last.y)}';

    final hijriAr = _hijriMonths(first, last, 'ar');
    final gregAr = DateFormat.MMMM('ar').format(month);
    final hijriSide = _hijriMonths(first, last, sideLang);
    final gregSide = _cap(DateFormat.MMMM(sideLang).format(month));

    Widget line(String text, TextStyle style, {bool rtl = false}) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            textAlign: TextAlign.center,
            textDirection: rtl ? ui.TextDirection.rtl : ui.TextDirection.ltr,
            style: style,
          ),
        );

    Widget divider() => Container(
          width: 1,
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _CalendarColors.blue.withOpacity(0),
                _CalendarColors.blue.withOpacity(0.6),
                _CalendarColors.blue.withOpacity(0),
              ],
            ),
          ),
        );

    Widget arrow(IconData icon, String tip, VoidCallback onTap) => IconButton(
          tooltip: tip,
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 34, height: 40),
          icon: Icon(icon, size: 22, color: _CalendarColors.blueBright),
          onPressed: onTap,
        );

    const monthHijri = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: _CalendarColors.goldBright,
      height: 1.15,
    );
    const monthGreg = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w600,
      color: _CalendarColors.blueBright,
      letterSpacing: 0.3,
      height: 1.15,
    );

    final ml = MaterialLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      // Posiciones fijas: árabe a la izquierda y el otro idioma a la derecha,
      // también cuando la app está en árabe (RTL).
      child: Row(
        textDirection: ui.TextDirection.ltr,
        children: [
          arrow(Icons.chevron_left, ml.previousMonthTooltip, onPrevious),
          Expanded(
            flex: 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line(hijriAr, monthHijri, rtl: true),
                const SizedBox(height: 4),
                line(gregAr, monthGreg, rtl: true),
              ],
            ),
          ),
          divider(),
          Expanded(
            flex: 4,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line(
                  '$hijriYear هـ',
                  const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: _CalendarColors.gold,
                    height: 1.1,
                  ),
                  rtl: true,
                ),
                const SizedBox(height: 3),
                line(
                  '${month.year}',
                  const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 1.2,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
          divider(),
          Expanded(
            flex: 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                line(hijriSide, monthHijri),
                const SizedBox(height: 4),
                line(gregSide, monthGreg),
              ],
            ),
          ),
          arrow(Icons.chevron_right, ml.nextMonthTooltip, onNext),
        ],
      ),
    );
  }
}

class _FixedMoonBackdrop extends StatelessWidget {
  final MoonInfo moon;

  const _FixedMoonBackdrop({required this.moon});

  @override
  Widget build(BuildContext context) {
    final asset = 'assets/images/moon_phases_nasa/${moon.phaseIndex}_'
        '${_moonPhaseAssetNames[moon.phaseIndex]}.png';
    return IgnorePointer(
      child: Center(
        child: RepaintBoundary(
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 1.2, sigmaY: 1.2),
            child: Image.asset(
              asset,
              width: 200,
              height: 200,
              fit: BoxFit.contain,
              // Se decodifica al tamaño mostrado (no ~1000 px): menos memoria y sin tirones.
              cacheWidth: (200 * MediaQuery.devicePixelRatioOf(context)).round(),
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              color: Colors.white.withOpacity(0.62),
              colorBlendMode: BlendMode.modulate,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  final DateTime month;
  final DateTime selected;
  final HijriService hs;
  final Locale locale;
  final NumberFormat nf;
  final ValueChanged<DateTime> onSelect;

  const _CalendarGrid({
    super.key,
    required this.month,
    required this.selected,
    required this.hs,
    required this.locale,
    required this.nf,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final lc = locale.toString();
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final offset = month.weekday % 7;
    final weekCount = ((offset + days + 6) ~/ 7).clamp(4, 6);

    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat.E(lc).format(DateTime(2023, 1, 1 + i)),
                    style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        GridView.builder(
          itemCount: weekCount * 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 3,
            crossAxisSpacing: 3,
            childAspectRatio: 1.18,
          ),
          itemBuilder: (context, index) {
            if (index < offset || index >= offset + days) {
              return const SizedBox.shrink();
            }
            final day = index - offset + 1;
            final date = DateTime(month.year, month.month, day);
            final hijri = hs.fromGregorian(date);
            final eventKeys = eventsOn(hijri);
            return _CalendarDay(
              key: ValueKey('${date.year}-${date.month}-${date.day}'),
              day: day,
              hijriDay: hijri.d,
              selected: DateUtils.isSameDay(date, selected),
              today: DateUtils.isSameDay(date, DateTime.now()),
              isRamadan: hijri.m == 9,
              hasEvent: eventKeys.isNotEmpty,
              nf: nf,
              onTap: () => onSelect(date),
            );
          },
        ),
      ],
    );
  }
}

class _CalendarDay extends StatelessWidget {
  final int day;
  final int hijriDay;
  final bool selected;
  final bool today;
  final bool isRamadan;
  final bool hasEvent;
  final NumberFormat nf;
  final VoidCallback onTap;

  const _CalendarDay({
    super.key,
    required this.day,
    required this.hijriDay,
    required this.selected,
    required this.today,
    required this.isRamadan,
    required this.hasEvent,
    required this.nf,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlight = selected || hasEvent || isRamadan;
    final glow = hasEvent
        ? _CalendarColors.event
        : isRamadan
            ? _CalendarColors.ramadan
            : _CalendarColors.blue;
    final gregorianColor = selected
        ? Colors.black
        : isRamadan
            ? _CalendarColors.goldBright
            : _CalendarColors.blue;
    final hijriColor = selected
        ? Colors.black.withOpacity(0.78)
        : isRamadan
            ? _CalendarColors.goldBright
            : _CalendarColors.gold;

    return Semantics(
      button: true,
      label: '${nf.format(day)}, ${nf.format(hijriDay)}',
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _CalendarParticlesPainter(
            seed: day + hijriDay,
            visible: hasEvent || isRamadan,
            color: glow,
          ),
          child: RepaintBoundary(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                margin: const EdgeInsets.all(1),
                decoration: BoxDecoration(
              color: selected
                  ? _CalendarColors.goldBright
                  : isRamadan
                      ? _CalendarColors.ramadan.withOpacity(0.28)
                      : hasEvent
                          ? _CalendarColors.event.withOpacity(0.18)
                          : Colors.white.withOpacity(0.035),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected
                    ? Colors.white.withOpacity(0.92)
                    : today
                        ? _CalendarColors.blueBright
                        : highlight
                            ? glow.withOpacity(hasEvent ? 0.95 : 0.72)
                            : Colors.white.withOpacity(0.13),
                width: selected || hasEvent ? 1.4 : 1,
              ),
              boxShadow: highlight
                  ? [
                      BoxShadow(
                        color: glow.withOpacity(hasEvent ? 0.48 : 0.20),
                        blurRadius: hasEvent ? 10 : 6,
                        spreadRadius: hasEvent ? 0.5 : 0,
                      ),
                    ]
                  : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      nf.format(day),
                      style: TextStyle(
                        color: gregorianColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      nf.format(hijriDay),
                      style: TextStyle(
                        color: hijriColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                ),
              ),
            ),
          ),
        ),
    );
  }
}

class _CalendarParticlesPainter extends CustomPainter {
  final int seed;
  final bool visible;
  final Color color;

  const _CalendarParticlesPainter({
    required this.seed,
    required this.visible,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!visible) return;
    final points = <Offset>[
      Offset(0.18 + (seed % 3) * 0.06, 0.17),
      Offset(0.82 - (seed % 2) * 0.08, 0.28),
      Offset(0.24, 0.82 - (seed % 3) * 0.05),
    ];
    final dot = Paint()..color = color.withOpacity(0.82);
    final ray = Paint()
      ..color = color.withOpacity(0.52)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < points.length; i++) {
      final p = Offset(points[i].dx * size.width, points[i].dy * size.height);
      final radius = i == 0 ? 1.5 : 1.0;
      canvas.drawCircle(p, radius, dot);
      if (i == 0) {
        canvas.drawLine(p - const Offset(3, 0), p + const Offset(3, 0), ray);
        canvas.drawLine(p - const Offset(0, 3), p + const Offset(0, 3), ray);
      }
    }
  }

  @override
  bool shouldRepaint(_CalendarParticlesPainter old) =>
      old.seed != seed || old.visible != visible || old.color != color;
}

class _SelectedDay extends StatelessWidget {
  final DateTime selected;
  final HDate hijri;
  final Locale locale;
  final AppLocalizations t;
  final NumberFormat nf;

  const _SelectedDay({
    required this.selected,
    required this.hijri,
    required this.locale,
    required this.t,
    required this.nf,
  });

  @override
  Widget build(BuildContext context) {
    final lc = locale.toString();
    final selectedEvents = eventsOn(hijri);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${DateFormat.yMMMMEEEEd(lc).format(selected)}  ·  ${nf.format(hijri.d)} ${hijriMonthName(hijri.m, locale.languageCode)} ${nf.format(hijri.y)}',
          style: const TextStyle(fontSize: 16, color: AppColors.gold),
        ),
        const SizedBox(height: 4),
        Text(t.calculatedDate, style: const TextStyle(color: AppColors.text2, fontSize: 11)),
        const SizedBox(height: 12),
        Text(t.eventsTitle, style: const TextStyle(color: AppColors.goldLight)),
        const SizedBox(height: 4),
        if (selectedEvents.isEmpty)
          Text(t.noEvents, style: const TextStyle(color: AppColors.text2))
        else
          for (final event in selectedEvents) Text('• ${eventName(t, event)}'),
      ],
    );
  }
}
