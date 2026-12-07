import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/hijri_service.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_surface.dart';
import '../../core/widgets/native_liquid_glass.dart';
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';
import 'moon.dart';
import 'moon_painter.dart';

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

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _selected;
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selected = DateTime(now.year, now.month, now.day);
    _displayedMonth = DateTime(now.year, now.month);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
      );
    });
  }

  void _select(DateTime date) {
    setState(() {
      _selected = date;
      _displayedMonth = DateTime(date.year, date.month);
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
    final now = DateTime.now();
    final dateFmt = DateFormat.yMMMd(lc);
    final selectedHijri = hs.fromGregorian(_selected);

    return ListView(
      padding: pagePadding(context),
      children: [
        _MoonSummary(
          moon: moon,
          nf: nf,
          dateFmt: dateFmt,
          t: t,
          now: now,
        ),
        const SizedBox(height: 16),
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
        const SizedBox(height: 12),
        GlassSurface(
          radius: 20,
          padding: const EdgeInsets.all(16),
          child: _SelectedDay(
            selected: _selected,
            hijri: selectedHijri,
            locale: locale,
            t: t,
            nf: nf,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          t.calendarNote,
          style: const TextStyle(color: AppColors.text2, fontSize: 12),
        ),
      ],
    );
  }
}

class _MoonSummary extends StatelessWidget {
  final MoonInfo moon;
  final NumberFormat nf;
  final DateFormat dateFmt;
  final AppLocalizations t;
  final DateTime now;

  const _MoonSummary({
    required this.moon,
    required this.nf,
    required this.dateFmt,
    required this.t,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    return GlassSurface(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        children: [
          SizedBox(
            width: 142,
            height: 142,
            child: CustomPaint(painter: MoonPainter(moon.phase)),
          ),
          const SizedBox(height: 10),
          Text(
            '${t.moonPhase}: ${t.illumination} ${nf.format((moon.illumination * 100).round())}%',
            style: const TextStyle(color: AppColors.goldLight),
          ),
          const SizedBox(height: 3),
          Text(
            t.moonAgeDays(nf.format(double.parse(moon.ageDays.toStringAsFixed(1)))),
            style: const TextStyle(color: AppColors.text2, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Text(
            '${t.nextNewMoon}: ${dateFmt.format(nextMoonEvent(now, full: false))}\n'
            '${t.nextFullMoon}: ${dateFmt.format(nextMoonEvent(now, full: true))}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text2, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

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
    final lc = locale.toString();
    final days = DateUtils.getDaysInMonth(month.year, month.month);
    final offset = month.weekday % 7;
    final monthTitle = DateFormat.yMMMM(lc).format(month);
    final firstHijri = hs.fromGregorian(DateTime(month.year, month.month, 1));
    final lastHijri = hs.fromGregorian(DateTime(month.year, month.month, days));
    final hijriTitle = firstHijri.m == lastHijri.m
        ? '${hijriMonthName(firstHijri.m, locale.languageCode)} ${nf.format(firstHijri.y)}'
        : '${hijriMonthName(firstHijri.m, locale.languageCode)} – ${hijriMonthName(lastHijri.m, locale.languageCode)}';

    return NativeLiquidGlass(
      glassId: 'calendar_month_panel',
      radius: 24,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() < 80) return;
          onSwipe(velocity < 0 ? 1 : -1);
        },
        child: GlassSurface(
          radius: 24,
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 16),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).previousMonthTooltip,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: onPrevious,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text(
                          monthTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: AppColors.gold,
                          ),
                        ),
                        Text(
                          hijriTitle,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.text2, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).nextMonthTooltip,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: onNext,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                      child: Center(
                        child: Text(
                          DateFormat.E(lc).format(DateTime(2023, 1, 1 + i)),
                          style: const TextStyle(color: AppColors.text2, fontSize: 11),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              GridView.builder(
                itemCount: offset + days,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  childAspectRatio: 0.9,
                ),
                itemBuilder: (context, index) {
                  if (index < offset) return const SizedBox();
                  final day = index - offset + 1;
                  final date = DateTime(month.year, month.month, day);
                  final hijri = hs.fromGregorian(date);
                  final event = eventsOn(hijri).isNotEmpty;
                  final isSelected = DateUtils.isSameDay(date, selected);
                  return _CalendarDay(
                    day: day,
                    hijriDay: hijri.d,
                    selected: isSelected,
                    hasEvent: event,
                    nf: nf,
                    onTap: () => onSelect(date),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  final int day;
  final int hijriDay;
  final bool selected;
  final bool hasEvent;
  final NumberFormat nf;
  final VoidCallback onTap;

  const _CalendarDay({
    required this.day,
    required this.hijriDay,
    required this.selected,
    required this.hasEvent,
    required this.nf,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.bg : AppColors.text;
    final secondary = selected ? AppColors.bg.withOpacity(0.72) : AppColors.text2;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: selected ? AppColors.gold : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: hasEvent && !selected ? AppColors.gold : AppColors.divider,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              nf.format(day),
              style: TextStyle(color: fg, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(
              nf.format(hijriDay),
              style: TextStyle(color: secondary, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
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
