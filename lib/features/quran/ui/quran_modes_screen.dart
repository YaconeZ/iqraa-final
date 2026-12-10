import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/page_insets.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../domain/quran_mode.dart';
import '../domain/riwaya.dart';
import 'quran_strings.dart';
import 'riwaya_picker.dart';

/// Pantalla con los tres modos. Cada uno tiene su icono y su acento para que no
/// parezca un menú genérico.
class QuranModesScreen extends StatelessWidget {
  final Riwaya riwaya;
  const QuranModesScreen({super.key, required this.riwaya});

  Future<void> _open(BuildContext context, String path) async {
    await NativeNavGate.hold();
    if (context.mounted) context.push(path);
  }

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
        Positioned.fill(
          child: ColoredBox(color: Color(0xB3000A18)),
        ),
        ListView(
          padding: pagePadding(context, top: 16, bottom: 32),
          children: [
        _RiwayaHeader(riwaya: riwaya),
        const SizedBox(height: 18),
        _ModeCard(
          icon: Icons.menu_book_rounded,
          accent: AppColors.gold,
          title: s.modeVisual,
          subtitle: s.modeVisualDesc,
          onTap: () => _open(context, '/quran/${QuranMode.visual.path}'),
        ),
        _ModeCard(
          icon: Icons.graphic_eq_rounded,
          accent: const Color(0xFFB8E6D4),
          title: s.modeAudiovisual,
          subtitle: s.modeAudiovisualDesc,
          onTap: () => _open(context, '/quran/${QuranMode.audiovisual.path}'),
        ),
        _ModeCard(
          icon: Icons.headphones_rounded,
          accent: const Color(0xFFD9C8F5),
          title: s.modeAudio,
          subtitle: s.modeAudioDesc,
          onTap: () => _open(context, '/quran/${QuranMode.audio.path}'),
        ),
          ],
        ),
      ],
    );
  }
}

class _RiwayaHeader extends StatelessWidget {
  final Riwaya riwaya;
  const _RiwayaHeader({required this.riwaya});

  @override
  Widget build(BuildContext context) {
    final s = QuranStrings.of(context);
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.recitation, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
          Text(riwaya.nameAr,
              textDirection: TextDirection.rtl,
              style: GoogleFonts.amiri(fontSize: 26, height: 1.3, color: AppColors.goldLight)),
        ]),
      ),
      TextButton(onPressed: () => showRiwayaPicker(context), child: Text(s.change)),
    ]);
  }
}

class _ModeCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title, subtitle;
  final VoidCallback onTap;
  const _ModeCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.16),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, size: 28, color: accent),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 18, color: AppColors.goldLight)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(color: AppColors.text2, fontSize: 13, height: 1.35)),
                ]),
              ),
              Icon(rtl ? Icons.chevron_left : Icons.chevron_right, color: AppColors.text2),
            ]),
          ),
        ),
      ),
    );
  }
}
