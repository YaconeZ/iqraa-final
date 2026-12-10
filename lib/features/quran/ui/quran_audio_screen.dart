import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../data/audio_controller.dart';
import '../data/downloads.dart';
import '../data/mushaf_repository.dart';
import '../data/quran_prefs.dart';
import '../data/quran_providers.dart';
import '../domain/recitation.dart';
import '../domain/riwaya.dart';
import 'download_button.dart';
import 'mini_player.dart';
import 'quran_strings.dart';
import 'reciter_picker.dart';

/// Modo Solo audio: las 114 suras con el recitador elegido, estilo reproductor de música o
/// podcast. Streaming por defecto; descargas opcionales para escuchar sin conexión.
class QuranAudioScreen extends ConsumerStatefulWidget {
  const QuranAudioScreen({super.key});

  @override
  ConsumerState<QuranAudioScreen> createState() => _QuranAudioScreenState();
}

class _QuranAudioScreenState extends ConsumerState<QuranAudioScreen> {
  int _tab = 0;

  @override
  void dispose() {
    NativeNavGate.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final riwaya = ref.watch(quranRiwayaProvider) ?? Riwaya.hafs;
    final s = QuranStrings.of(context);
    return AppBackground(
      child: Stack(
        fit: StackFit.expand,
        children: [
          const Positioned.fill(
            child: Image(image: AssetImage('assets/images/audio_background.jpg'), fit: BoxFit.cover),
          ),
          const Positioned.fill(child: ColoredBox(color: Color(0xB0000810))),
          Scaffold(
            backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(s.modeAudio),
          actions: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Center(
                child: Chip(
                  label: Text(s.ar ? riwaya.nameAr : riwaya.nameLatin, style: const TextStyle(fontSize: 12)),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ),
        body: Column(children: [
          _ReciterCard(riwaya: riwaya),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, icon: const Icon(Icons.format_list_numbered), label: Text(s.tabSuras)),
                ButtonSegment(value: 1, icon: const Icon(Icons.download_done_rounded), label: Text(s.tabDownloads)),
              ],
              selected: {_tab},
              onSelectionChanged: (v) => setState(() => _tab = v.first),
            ),
          ),
          Expanded(child: _tab == 0 ? _SuraList(riwaya: riwaya) : _DownloadsList(riwaya: riwaya)),
          const MiniPlayer(),
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ]),
          ),
        ],
      ),
    );
  }
}

class _ReciterCard extends ConsumerWidget {
  final Riwaya riwaya;
  const _ReciterCard({required this.riwaya});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final rec = ref.watch(currentRecitationProvider(riwaya));
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Card(
        color: AppColors.card,
        child: ListTile(
          leading: const Icon(Icons.record_voice_over_outlined, color: AppColors.gold),
          title: Text(
            rec.when(
              data: (r) => r?.reciterName ?? s.noReciters,
              loading: () => '…',
              error: (_, __) => s.recitersError,
            ),
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.start,
          ),
          subtitle: Text(
            rec.valueOrNull?.moshafName ?? s.reciter,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.start,
            style: const TextStyle(color: AppColors.text2, fontSize: 12),
          ),
          trailing: TextButton(onPressed: () => showReciterPicker(context, riwaya), child: Text(s.change)),
          onTap: () => showReciterPicker(context, riwaya),
        ),
      ),
    );
  }
}

class _SuraList extends ConsumerWidget {
  final Riwaya riwaya;
  const _SuraList({required this.riwaya});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final rec = ref.watch(currentRecitationProvider(riwaya)).valueOrNull;
    final names = ref.watch(suraNamesProvider).valueOrNull;
    final lang = Localizations.localeOf(context).languageCode;
    final tr = lang == 'es' ? ref.watch(suraTranslationsProvider('es')).valueOrNull : null;
    final st = ref.watch(quranAudioProvider);
    final ctrl = ref.read(quranAudioProvider.notifier);
    if (names == null) return const Center(child: CircularProgressIndicator());
    return ListView.builder(
      itemCount: 114,
      itemBuilder: (context, i) {
        final sura = i + 1;
        final available = rec != null && rec.suras.contains(sura);
        final isCurrent = st.sura == sura && st.recitation?.key == rec?.key;
        final translation = tr?[sura];
        return ListTile(
          enabled: available,
          selected: isCurrent,
          selectedColor: AppColors.gold,
          leading: CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.card,
            child: isCurrent && st.playing
                ? const Icon(Icons.graphic_eq, size: 18, color: AppColors.gold)
                : Text('$sura', style: const TextStyle(fontSize: 13)),
          ),
          title: Text(names[i],
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.start,
              style: GoogleFonts.amiri(fontSize: 22)),
          subtitle: available
              ? (translation != null && translation.isNotEmpty ? Text(translation) : null)
              : Text(s.notAvailable, style: const TextStyle(fontSize: 12)),
          trailing: available ? DownloadButton(rec: rec!, sura: sura) : null,
          onTap: available
              ? () {
                  if (isCurrent) {
                    ctrl.togglePlay();
                  } else {
                    ctrl.play(rec!, sura, title: names[i]);
                  }
                }
              : null,
        );
      },
    );
  }
}

class _DownloadsList extends ConsumerWidget {
  final Riwaya riwaya;
  const _DownloadsList({required this.riwaya});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final dl = ref.watch(downloadsProvider);
    final names = ref.watch(suraNamesProvider).valueOrNull;
    final ctrl = ref.read(quranAudioProvider.notifier);
    final doneItems = [
      for (final d in dl.done.values)
        if (d.riwayaId == riwaya.id) d,
    ]..sort((a, b) {
        final c = a.reciterName.compareTo(b.reciterName);
        return c != 0 ? c : a.sura.compareTo(b.sura);
      });
    final active = [
      for (final p in dl.active.values)
        if (p.item != null && p.item!.riwayaId == riwaya.id) p,
    ];
    if (doneItems.isEmpty && active.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(s.nothingDownloaded,
              textAlign: TextAlign.center, style: const TextStyle(color: AppColors.text2)),
        ),
      );
    }
    String nameOf(int sura) => names != null && sura <= names.length ? names[sura - 1] : 'Sura $sura';
    return ListView(children: [
      for (final p in active)
        ListTile(
          leading: const Icon(Icons.downloading_rounded, color: AppColors.gold),
          title: Text(nameOf(p.item!.sura), textDirection: TextDirection.rtl, textAlign: TextAlign.start),
          subtitle: Text('${p.item!.reciterName} · ${p.status == DlStatus.paused ? s.paused : (p.status == DlStatus.error ? s.downloadError : s.downloading)}'),
          trailing: DownloadButton(rec: p.item!.toRecitation({p.item!.sura}), sura: p.item!.sura),
        ),
      for (final d in doneItems)
        ListTile(
          leading: const Icon(Icons.offline_pin_outlined, color: Color(0xFF8FD9A8)),
          title: Text(nameOf(d.sura), textDirection: TextDirection.rtl, textAlign: TextAlign.start),
          subtitle: Text('${d.reciterName} · ${(d.bytes / 1048576).toStringAsFixed(1)} MB'),
          trailing: IconButton(
            tooltip: s.deleteDownload,
            icon: const Icon(Icons.delete_outline, color: AppColors.text2),
            onPressed: () => ref.read(downloadsProvider.notifier).remove(d.moshafId, d.sura),
          ),
          onTap: () {
            // Cola = todo lo descargado de ese recitador, para poder pasar a la siguiente sin red.
            final suras = {
              for (final x in dl.done.values)
                if (x.moshafId == d.moshafId) x.sura,
            };
            ctrl.play(d.toRecitation(suras), d.sura, title: nameOf(d.sura));
          },
        ),
    ]);
  }
}
