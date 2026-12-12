import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/habits/habit_models.dart';
import '../../core/habits/habit_strings.dart';
import '../../core/habits/habits_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import 'adhan_scheduler.dart';

Future<void> showPrayerLogSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PrayerLogSheet(),
    );

/// Oraciones de hoy: permite confirmar «Sí, he rezado» o «Todavía no» desde la app, también
/// después de haber dicho «Todavía no» en la notificación. Es una declaración del usuario.
class PrayerLogSheet extends ConsumerWidget {
  const PrayerLogSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(habitsProvider);
    final hs = HabitStrings.of(context);
    final t = AppLocalizations.of(context)!;
    final times = ref.watch(todayTimesProvider);
    final now = DateTime.now();
    final key = dateKey(now);
    final log = ref.read(habitsProvider.notifier).day(key);
    final names = [t.fajr, t.dhuhr, t.asr, t.maghrib, t.isha];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: const Color(0xF2080C12),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.divider),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(hs.logTitle, style: const TextStyle(color: AppColors.goldLight, fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (times == null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(hs.logNoLocation, style: const TextStyle(color: AppColors.text2)),
              )
            else
              for (var i = 0; i < 5; i++)
                _PrayerRow(
                  name: names[i],
                  time: TimeOfDay.fromDateTime(times[i]!).format(context),
                  record: log.prayers[i],
                  reached: !now.isBefore(times[i]!),
                  onYes: () => _answer(ref, key, i, times[i]!, true),
                  onNotYet: () => _answer(ref, key, i, times[i]!, false),
                ),
            const SizedBox(height: 10),
            Text(hs.logNote, style: const TextStyle(color: AppColors.text2, fontSize: 12, height: 1.4)),
          ],
        ),
      ),
    );
  }

  Future<void> _answer(WidgetRef ref, String day, int prayer, DateTime at, bool yes) async {
    await ref.read(habitsProvider.notifier).answerPrayer(
          day: day,
          prayer: prayer,
          scheduledAtMs: at.millisecondsSinceEpoch,
          yes: yes,
          nowMs: DateTime.now().millisecondsSinceEpoch,
          via: 'app',
        );
    // Ya respondió: la notificación de seguimiento de esa oración sobra.
    await ref.read(adhanSchedulerProvider).cancelFollowUp(day, prayer);
  }
}

class _PrayerRow extends StatelessWidget {
  final String name, time;
  final PrayerRecord? record;
  final bool reached;
  final VoidCallback onYes, onNotYet;
  const _PrayerRow({
    required this.name,
    required this.time,
    required this.record,
    required this.reached,
    required this.onYes,
    required this.onNotYet,
  });

  @override
  Widget build(BuildContext context) {
    final hs = HabitStrings.of(context);
    final status = record?.status ?? PrayerStatus.unconfirmed;
    final label = switch (status) {
      PrayerStatus.unconfirmed => hs.statusUnconfirmed,
      PrayerStatus.notYet => hs.statusNotYet,
      PrayerStatus.onTime => hs.statusOnTime,
      PrayerStatus.lateConfirmed => hs.statusLate,
    };
    final confirmedAt = record?.confirmedAtMs;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 92,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w600)),
              Text(time, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
            ]),
          ),
          Expanded(
            child: status.isConfirmed
                ? Row(children: [
                    const Icon(Icons.check_circle_outline, size: 18, color: AppColors.gold),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        confirmedAt == null
                            ? label
                            : '$label · ${hs.confirmedAt(TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(confirmedAt)).format(context))}',
                        style: const TextStyle(color: AppColors.text2, fontSize: 12),
                      ),
                    ),
                  ])
                : !reached
                    ? Text(hs.notTimeYet, style: const TextStyle(color: AppColors.text2, fontSize: 12))
                    : Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                          onPressed: onYes,
                          child: Text(hs.btnYes, style: const TextStyle(fontSize: 12)),
                        ),
                        if (status == PrayerStatus.notYet)
                          Text(label, style: const TextStyle(color: AppColors.text2, fontSize: 12))
                        else
                          TextButton(
                            style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: AppColors.text2),
                            onPressed: onNotYet,
                            child: Text(hs.btnNotYet, style: const TextStyle(fontSize: 12)),
                          ),
                      ]),
          ),
        ],
      ),
    );
  }
}
