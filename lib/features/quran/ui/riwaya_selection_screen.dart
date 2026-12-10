import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/page_insets.dart';
import '../data/quran_prefs.dart';
import '../domain/riwaya.dart';
import 'quran_strings.dart';
import 'riwaya_card.dart';

/// Primera vez en el Corán: hay que elegir Warsh o Hafs para continuar. No hay
/// valor por defecto ni botón de omitir; «Continuar» se activa al elegir.
class RiwayaSelectionScreen extends ConsumerStatefulWidget {
  const RiwayaSelectionScreen({super.key});

  @override
  ConsumerState<RiwayaSelectionScreen> createState() => _RiwayaSelectionScreenState();
}

class _RiwayaSelectionScreenState extends ConsumerState<RiwayaSelectionScreen> {
  Riwaya? _picked;

  @override
  Widget build(BuildContext context) {
    final s = QuranStrings.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(
          child: Image(
            image: AssetImage('assets/images/mushaf_background.png'),
            fit: BoxFit.cover,
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0xB3000A18))),
        SingleChildScrollView(
          padding: pagePadding(context, top: 28, bottom: 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Icon(Icons.menu_book_outlined, size: 48, color: AppColors.gold),
        const SizedBox(height: 16),
        Text(s.chooseTitle,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, color: AppColors.goldLight)),
        const SizedBox(height: 10),
        Text(s.chooseBody,
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2, height: 1.4)),
        const SizedBox(height: 24),
        for (final r in Riwaya.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: RiwayaCard(riwaya: r, selected: _picked == r, onTap: () => setState(() => _picked = r)),
          ),
        const SizedBox(height: 6),
        FilledButton(
          onPressed: _picked == null ? null : () => ref.read(quranRiwayaProvider.notifier).select(_picked!),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(s.continueLabel),
        ),
        const SizedBox(height: 12),
        Text(s.changeLater,
            textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
          ]),
        ),
      ],
    );
  }
}
