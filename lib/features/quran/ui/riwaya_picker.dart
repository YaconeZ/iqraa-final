import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../data/quran_prefs.dart';
import '../domain/riwaya.dart';
import 'quran_strings.dart';
import 'riwaya_card.dart';

/// Hoja inferior para cambiar la recitación (Ajustes y cabecera de los modos).
Future<void> showRiwayaPicker(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bg2,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => const _RiwayaPickerSheet(),
    );

class _RiwayaPickerSheet extends ConsumerWidget {
  const _RiwayaPickerSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final current = ref.watch(quranRiwayaProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.settingsTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, color: AppColors.goldLight)),
          const SizedBox(height: 16),
          for (final r in Riwaya.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: RiwayaCard(
                riwaya: r,
                selected: current == r,
                onTap: () async {
                  await ref.read(quranRiwayaProvider.notifier).select(r);
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
          Text(s.changeNote,
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
        ]),
      ),
    );
  }
}
