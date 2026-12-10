import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_background.dart';
import '../data/audio_controller.dart';
import '../data/mushaf_repository.dart';
import '../data/quran_providers.dart';
import 'download_button.dart';
import 'quran_strings.dart';
import 'sleep_timer_sheet.dart';

String _fmt(Duration d) {
  final h = d.inHours, m = d.inMinutes.remainder(60), s = d.inSeconds.remainder(60);
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Reproductor completo, como el de un podcast o de música: barra de progreso, ±10 s,
/// anterior/siguiente sura, velocidad, repetir, temporizador de apagado y descarga.
class QuranPlayerScreen extends ConsumerWidget {
  const QuranPlayerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final st = ref.watch(quranAudioProvider);
    final ctrl = ref.read(quranAudioProvider.notifier);
    final rec = st.recitation, sura = st.sura;
    if (rec == null || sura == null) {
      return AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(),
          body: Center(child: Text(s.nothingPlaying, style: const TextStyle(color: AppColors.text2))),
        ),
      );
    }
    final names = ref.watch(suraNamesProvider).valueOrNull;
    final title = names != null && sura <= names.length ? names[sura - 1] : '$sura';
    final lang = Localizations.localeOf(context).languageCode;
    final translations = ref.watch(suraTranslationsProvider('es')).valueOrNull;
    final tr = lang == 'es' && translations != null ? translations[sura] : null;
    final width = MediaQuery.sizeOf(context).width;
    final art = (width * 0.62).clamp(160.0, 280.0).toDouble();
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          title: Text(s.nowPlaying, style: const TextStyle(fontSize: 15)),
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF030507),
                Color(0xFF071019),
                Color(0xFF0A1720),
                Color(0xFF0B211F),
                Color(0xFF050A0D),
              ],
              stops: [0.0, 0.28, 0.55, 0.78, 1.0],
            ),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Column(children: [
              Container(
                width: art,
                height: art,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(colors: [Color(0xFF1B2A3B), AppColors.bg2]),
                  border: Border.all(color: AppColors.gold.withOpacity(0.6), width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(title,
                        textDirection: TextDirection.rtl,
                        style: GoogleFonts.amiri(fontSize: 46, color: AppColors.goldLight)),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Card(
                margin: EdgeInsets.zero,
                color: AppColors.card.withOpacity(0.82),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  child: Column(children: [
                    Text(title, textDirection: TextDirection.rtl, style: GoogleFonts.amiri(fontSize: 26, color: AppColors.goldLight)),
              if (tr != null && tr.isNotEmpty) Text(tr, style: const TextStyle(color: AppColors.text2)),
                    const SizedBox(height: 4),
                    Text(rec.reciterName, textDirection: TextDirection.rtl, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                    Text('${s.ar ? rec.riwaya.nameAr : rec.riwaya.nameLatin}${st.offline ? ' · ${s.offlineBadge}' : ''}', style: const TextStyle(color: AppColors.text2, fontSize: 12)),
                  ]),
                ),
              ),
              const SizedBox(height: 18),
              _SeekBar(ctrl: ctrl, duration: st.duration),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                  tooltip: s.previous,
                  iconSize: 36,
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: ctrl.previous,
                ),
                IconButton(
                  tooltip: s.back10,
                  iconSize: 32,
                  icon: const Icon(Icons.replay_10_rounded),
                  onPressed: () => ctrl.skip(const Duration(seconds: -10)),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 72,
                  height: 72,
                  child: st.loading && !st.playing
                      ? const Padding(padding: EdgeInsets.all(22), child: CircularProgressIndicator(strokeWidth: 3))
                      : IconButton.filled(
                          tooltip: st.playing ? s.pause : s.play,
                          iconSize: 42,
                          style: IconButton.styleFrom(
                              backgroundColor: AppColors.gold, foregroundColor: AppColors.bg),
                          icon: Icon(st.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                          onPressed: ctrl.togglePlay,
                        ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: s.forward10,
                  iconSize: 32,
                  icon: const Icon(Icons.forward_10_rounded),
                  onPressed: () => ctrl.skip(const Duration(seconds: 10)),
                ),
                IconButton(
                  tooltip: s.next,
                  iconSize: 36,
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: () => ctrl.next(),
                ),
              ]),
              if (st.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(st.error!,
                      textAlign: TextAlign.center, style: const TextStyle(color: Colors.orangeAccent, fontSize: 12.5)),
                ),
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                // Repetir: apagado -> esta sura -> todas
                IconButton(
                  tooltip: switch (st.repeat) {
                    QuranRepeatMode.off => s.repeatOff,
                    QuranRepeatMode.one => s.repeatOne,
                    QuranRepeatMode.all => s.repeatAll,
                  },
                  icon: Icon(
                    st.repeat == QuranRepeatMode.one ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                    color: st.repeat == QuranRepeatMode.off ? AppColors.text2 : AppColors.gold,
                  ),
                  onPressed: () => ctrl.setRepeat(switch (st.repeat) {
                    QuranRepeatMode.off => QuranRepeatMode.one,
                    QuranRepeatMode.one => QuranRepeatMode.all,
                    QuranRepeatMode.all => QuranRepeatMode.off,
                  }),
                ),
                PopupMenuButton<double>(
                  tooltip: s.speed,
                  initialValue: st.speed,
                  onSelected: ctrl.setSpeed,
                  itemBuilder: (_) => [
                    for (final v in const [0.75, 1.0, 1.25, 1.5, 2.0])
                      PopupMenuItem(value: v, child: Text('${v}x')),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text('${st.speed}x',
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: st.speed == 1.0 ? AppColors.text2 : AppColors.gold)),
                  ),
                ),
                ValueListenableBuilder<Duration?>(
                  valueListenable: ctrl.sleepRemaining,
                  builder: (context, left, _) {
                    final on = left != null || st.sleepEndOfSura;
                    return TextButton.icon(
                      onPressed: () => showSleepTimerSheet(context, ctrl, st),
                      icon: Icon(Icons.bedtime_outlined, color: on ? AppColors.gold : AppColors.text2),
                      label: Text(
                        left != null ? _fmt(left) : (st.sleepEndOfSura ? s.sleepEndOfSura : s.sleepTimer),
                        style: TextStyle(color: on ? AppColors.gold : AppColors.text2, fontSize: 12.5),
                      ),
                    );
                  },
                ),
                DownloadButton(rec: rec, sura: sura),
              ]),
              if (!st.offline)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(s.streamingNote,
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2, fontSize: 11.5)),
                ),
            ]),
          ),
        ),
        ),
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  final QuranAudioController ctrl;
  final Duration duration;
  const _SeekBar({required this.ctrl, required this.duration});

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final total = widget.duration.inMilliseconds.toDouble();
    return StreamBuilder<Duration>(
      stream: widget.ctrl.positionStream,
      builder: (context, snap) {
        final pos = (snap.data ?? Duration.zero).inMilliseconds.toDouble();
        final value = (_drag ?? pos).clamp(0.0, total > 0 ? total : 1.0).toDouble();
        return Column(children: [
          Slider(
            value: value,
            max: total > 0 ? total : 1.0,
            onChanged: total > 0 ? (v) => setState(() => _drag = v) : null,
            onChangeEnd: (v) {
              widget.ctrl.seek(Duration(milliseconds: v.round()));
              setState(() => _drag = null);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(_fmt(Duration(milliseconds: value.round())),
                  style: const TextStyle(color: AppColors.text2, fontSize: 12)),
              Text(_fmt(widget.duration), style: const TextStyle(color: AppColors.text2, fontSize: 12)),
            ]),
          ),
        ]);
      },
    );
  }
}
