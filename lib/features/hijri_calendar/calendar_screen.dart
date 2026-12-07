import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/hijri_service.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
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
  int? _year, _month; // mes mostrado; null = el del día seleccionado

  // Caché del mes: seleccionar un día no vuelve a convertir las ~30 fechas.
  String? _monthKey;
  int _days = 0, _offset = 0;
  List<DateTime> _greg = const [];

  void _ensureMonth(HijriService hs, int y, int m) {
    final key = '$y-$m-${hs.method.index}-${hs.adjust}';
    if (key == _monthKey) return;
    _monthKey = key;
    _days = hs.daysInMonth(y, m);
    _greg = [for (var d = 1; d <= _days; d++) hs.toGregorian(y, m, d)];
    _offset = _greg.first.weekday % 7; // domingo = 0
  }

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _selected = DateTime(n.year, n.month, n.day);
  }

  void _shift(HijriService hs, int d) {
    final h = hs.fromGregorian(_selected);
    var y = _year ?? h.y, m = (_month ?? h.m) + d;
    if (m > 12) { m = 1; y++; }
    if (m < 1) { m = 12; y--; }
    setState(() { _year = y; _month = m; });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final hs = ref.watch(hijriServiceProvider);
    final locale = Localizations.localeOf(context);
    final lc = locale.toString();
    final nf = NumberFormat('0', lc);

    final selH = hs.fromGregorian(_selected);
    final y = _year ?? selH.y, m = _month ?? selH.m;
    _ensureMonth(hs, y, m);
    final moon = moonFor(_selected);
    final now = DateTime.now();
    final dateFmt = DateFormat.yMMMd(lc);
    final selEvents = eventsOn(selH);

    return ListView(padding: pagePadding(context), children: [
      Center(
        child: SizedBox(width: 96, height: 96, child: CustomPaint(painter: MoonPainter(moon.phase))),
      ),
      const SizedBox(height: 8),
      Center(
        child: Text('${t.moonPhase}: ${t.illumination} ${nf.format((moon.illumination * 100).round())}%',
            style: const TextStyle(color: AppColors.goldLight)),
      ),
      Center(
        child: Text(t.moonAgeDays(nf.format(double.parse(moon.ageDays.toStringAsFixed(1)))),
            style: const TextStyle(color: AppColors.text2, fontSize: 12)),
      ),
      const SizedBox(height: 4),
      Center(
        child: Text(
            '${t.nextNewMoon}: ${dateFmt.format(nextMoonEvent(now, full: false))}\n'
            '${t.nextFullMoon}: ${dateFmt.format(nextMoonEvent(now, full: true))}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.text2, fontSize: 12)),
      ),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _shift(hs, -1)),
        Text('${hijriMonthName(m, locale.languageCode)} ${nf.format(y)}',
            style: const TextStyle(fontSize: 18, color: AppColors.gold)),
        IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => _shift(hs, 1)),
      ]),
      Row(children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Center(
              child: Text(DateFormat.E(lc).format(DateTime(2023, 1, 1 + i)),
                  style: const TextStyle(color: AppColors.text2, fontSize: 11)),
            ),
          ),
      ]),
      const SizedBox(height: 4),
      GridView.count(
        crossAxisCount: 7,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < _offset; i++) const SizedBox(),
          for (var d = 1; d <= _days; d++) _cell(y, m, d, nf),
        ],
      ),
      const SizedBox(height: 12),
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${nf.format(selH.d)} ${hijriMonthName(selH.m, locale.languageCode)} ${nf.format(selH.y)}',
              style: const TextStyle(fontSize: 18, color: AppColors.gold)),
          Text(DateFormat.yMMMMEEEEd(lc).format(_selected),
              style: const TextStyle(color: AppColors.text2)),
          Text(t.calculatedDate, style: const TextStyle(color: AppColors.text2, fontSize: 11)),
          const SizedBox(height: 12),
          Text(t.eventsTitle, style: const TextStyle(color: AppColors.goldLight)),
          const SizedBox(height: 4),
          if (selEvents.isEmpty)
            Text(t.noEvents, style: const TextStyle(color: AppColors.text2))
          else
            for (final e in selEvents) Text('• ${eventName(t, e)}'),
        ]),
      ),
      const SizedBox(height: 12),
      Text(t.calendarNote, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
    ]);
  }

  Widget _cell(int y, int m, int d, NumberFormat nf) {
    final g = _greg[d - 1];
    final sel = g.year == _selected.year && g.month == _selected.month && g.day == _selected.day;
    final hasEvent = eventsOn(HDate(y, m, d)).isNotEmpty;
    final fg = sel ? AppColors.bg : AppColors.text;
    final fg2 = sel ? AppColors.bg : AppColors.text2;
    return InkWell(
      onTap: () => setState(() => _selected = DateTime(g.year, g.month, g.day)),
      child: Container(
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: sel ? AppColors.gold : AppColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: hasEvent && !sel ? AppColors.gold : AppColors.divider),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(nf.format(d), style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
          Text(nf.format(g.day), style: TextStyle(fontSize: 10, color: fg2)),
        ]),
      ),
    );
  }
}
