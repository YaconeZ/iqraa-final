import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/riwaya.dart';

/// Tarjeta de una recitación (nombre árabe grande + nombre latino). Se usa en la
/// pantalla de primera elección y en el selector de Ajustes.
class RiwayaCard extends StatelessWidget {
  final Riwaya riwaya;
  final bool selected;
  final VoidCallback onTap;
  const RiwayaCard({super.key, required this.riwaya, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '${riwaya.nameAr}, ${riwaya.nameLatin}',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: selected ? AppColors.gold : Colors.transparent, width: 1.6),
        ),
        child: AppCard(
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(riwaya.nameAr,
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.amiri(fontSize: 30, height: 1.3, color: AppColors.goldLight)),
                    const SizedBox(height: 2),
                    Text(riwaya.nameLatin,
                        style: const TextStyle(color: AppColors.text2, fontSize: 14)),
                  ]),
                ),
                Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: selected ? AppColors.gold : AppColors.text2),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
