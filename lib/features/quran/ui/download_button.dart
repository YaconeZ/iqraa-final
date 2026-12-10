import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../data/downloads.dart';
import '../domain/recitation.dart';
import 'quran_strings.dart';

/// Botón de descarga de una sura: descargar, progreso con pausa/reanudar/cancelar,
/// descargada (con opción de eliminar) y reintento si falla.
class DownloadButton extends ConsumerWidget {
  final Recitation rec;
  final int sura;
  const DownloadButton({super.key, required this.rec, required this.sura});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final key = dlKey(rec.moshafId, sura);
    final state = ref.watch(downloadsProvider);
    final dl = ref.read(downloadsProvider.notifier);

    if (state.done.containsKey(key)) {
      return PopupMenuButton<String>(
        tooltip: s.downloaded,
        icon: const Icon(Icons.download_done_rounded, color: Color(0xFF8FD9A8)),
        onSelected: (_) => dl.remove(rec.moshafId, sura),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: 'delete',
            child: Row(children: [
              const Icon(Icons.delete_outline, size: 20),
              const SizedBox(width: 8),
              Text(s.deleteDownload),
            ]),
          ),
        ],
      );
    }

    final p = state.active[key];
    if (p == null) {
      return IconButton(
        tooltip: s.download,
        icon: const Icon(Icons.download_rounded, color: AppColors.text2),
        onPressed: () => dl.start(rec, sura),
      );
    }

    final paused = p.status == DlStatus.paused;
    final failed = p.status == DlStatus.error;
    return PopupMenuButton<String>(
      tooltip: failed ? s.downloadError : (paused ? s.paused : s.downloading),
      onSelected: (v) {
        switch (v) {
          case 'pause':
            dl.pause(rec.moshafId, sura);
          case 'resume':
            dl.start(rec, sura);
          case 'cancel':
            dl.cancel(rec.moshafId, sura);
        }
      },
      itemBuilder: (_) => [
        if (p.status == DlStatus.downloading)
          PopupMenuItem(value: 'pause', child: _item(Icons.pause_rounded, s.pauseDownload)),
        if (paused) PopupMenuItem(value: 'resume', child: _item(Icons.play_arrow_rounded, s.resumeDownload)),
        if (failed) PopupMenuItem(value: 'resume', child: _item(Icons.refresh_rounded, s.retryDownload)),
        PopupMenuItem(value: 'cancel', child: _item(Icons.close_rounded, s.cancelDownload)),
      ],
      child: SizedBox(
        width: 48,
        height: 48,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              value: p.status == DlStatus.downloading && p.fraction == null ? null : (p.fraction ?? 0),
              color: failed ? Colors.orangeAccent : AppColors.gold,
              backgroundColor: AppColors.divider,
            ),
          ),
          Icon(
            failed ? Icons.error_outline : (paused ? Icons.play_arrow_rounded : Icons.pause_rounded),
            size: 16,
            color: failed ? Colors.orangeAccent : AppColors.gold,
          ),
        ]),
      ),
    );
  }

  Widget _item(IconData icon, String label) =>
      Row(children: [Icon(icon, size: 20), const SizedBox(width: 8), Text(label)]);
}
