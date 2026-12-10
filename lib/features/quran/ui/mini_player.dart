import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../data/audio_controller.dart';
import '../data/mushaf_repository.dart';
import 'quran_strings.dart';

/// Mini reproductor al pie de «Solo audio»: toca para abrir el reproductor completo.
class MiniPlayer extends ConsumerWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(quranAudioProvider);
    final rec = st.recitation, sura = st.sura;
    if (rec == null || sura == null) return const SizedBox.shrink();
    final ctrl = ref.read(quranAudioProvider.notifier);
    final s = QuranStrings.of(context);
    final names = ref.watch(suraNamesProvider).valueOrNull;
    final title = names != null && sura <= names.length ? names[sura - 1] : '$sura';
    return Material(
      color: AppColors.bg2,
      child: InkWell(
        onTap: () => context.push('/quran/player'),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          StreamBuilder<Duration>(
            stream: ctrl.positionStream,
            builder: (context, snap) {
              final total = st.duration.inMilliseconds;
              final v = total > 0 ? ((snap.data?.inMilliseconds ?? 0) / total).clamp(0.0, 1.0).toDouble() : 0.0;
              return LinearProgressIndicator(
                  value: v, minHeight: 2, color: AppColors.gold, backgroundColor: AppColors.divider);
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(fontSize: 18, color: AppColors.goldLight)),
                  Text(
                    '${rec.reciterName}${st.offline ? ' · ${s.offlineBadge}' : ''}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.text2, fontSize: 12),
                  ),
                ]),
              ),
              if (st.loading && !st.playing)
                const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5)),
                )
              else
                IconButton(
                  iconSize: 34,
                  tooltip: st.playing ? s.pause : s.play,
                  icon: Icon(st.playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                      color: AppColors.gold),
                  onPressed: ctrl.togglePlay,
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
