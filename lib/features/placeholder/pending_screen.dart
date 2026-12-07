import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';

/// Estado honesto: no se muestra contenido religioso sin fuente verificada.
class PendingScreen extends StatelessWidget {
  final bool quran;
  const PendingScreen({super.key, required this.quran});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return PageInsets(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(quran ? Icons.menu_book_outlined : Icons.auto_stories_outlined,
                size: 56, color: AppColors.gold),
            const SizedBox(height: 16),
            Text(t.pending, style: const TextStyle(fontSize: 20, color: AppColors.goldLight)),
            const SizedBox(height: 12),
            Text(quran ? t.pendingQuran : t.pendingHadith,
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2)),
          ]),
        ),
      ),
    );
  }
}
