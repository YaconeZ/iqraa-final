import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../data/audio_controller.dart';
import 'quran_strings.dart';

/// Temporizador de apagado: pausa el audio (con fundido) pasado un tiempo o al acabar la sura.
Future<void> showSleepTimerSheet(BuildContext context, QuranAudioController ctrl, AudioUiState st) {
  final s = QuranStrings.of(context);
  final active = ctrl.sleepRemaining.value != null || st.sleepEndOfSura;
  Widget tile(IconData icon, String label, VoidCallback onTap, BuildContext ctx) => ListTile(
        leading: Icon(icon),
        title: Text(label),
        onTap: () {
          onTap();
          Navigator.of(ctx).pop();
        },
      );
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bg2,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(s.sleepTimer, style: const TextStyle(fontSize: 18, color: AppColors.goldLight)),
          ),
          if (active) tile(Icons.timer_off_outlined, s.sleepOff, () => ctrl.setSleepTimer(null), ctx),
          for (final m in const [5, 10, 15, 30, 45, 60])
            tile(Icons.bedtime_outlined, s.minutes(m), () => ctrl.setSleepTimer(Duration(minutes: m)), ctx),
          tile(Icons.flag_outlined, s.sleepEndOfSura, ctrl.sleepAtEndOfSura, ctx),
          const SizedBox(height: 8),
        ]),
      ),
    ),
  );
}
