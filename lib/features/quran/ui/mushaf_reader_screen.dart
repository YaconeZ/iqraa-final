import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/settings_provider.dart';
import '../../../core/widgets/glass_nav_bar.dart';
import '../data/audio_controller.dart';
import '../data/mushaf_repository.dart';
import '../data/quran_prefs.dart';
import '../data/quran_providers.dart';
import '../domain/mushaf.dart';
import '../domain/riwaya.dart';
import 'mushaf_colors.dart';
import 'mushaf_page_view.dart';
import 'quran_strings.dart';
import 'reader_sheets.dart';
import 'reciter_picker.dart';

/// Modos Visual y Audiovisual: el Mushaf de 604 páginas a pantalla completa. Con [withAudio]
/// añade el reproductor y resalta la aleya que suena.
class MushafReaderScreen extends ConsumerStatefulWidget {
  final bool withAudio;
  const MushafReaderScreen({super.key, required this.withAudio});

  @override
  ConsumerState<MushafReaderScreen> createState() => _MushafReaderScreenState();
}

class _MushafReaderScreenState extends ConsumerState<MushafReaderScreen> {
  static final ValueNotifier<AyahRef?> _noActive = ValueNotifier<AyahRef?>(null);

  late final Riwaya _riwaya;
  late final PageController _pc;
  late final QuranAudioController _audio;
  int _page = 1;
  bool _chrome = true;
  bool _follow = true;
  bool _auto = false;
  bool _synced = false;
  bool _reciterPrompted = false;
  AyahRef? _selected;
  int? _savedPage;
  MushafData? _data;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _riwaya = ref.read(quranRiwayaProvider) ?? Riwaya.hafs;
    final prefs = ref.read(prefsProvider);
    final saved = prefs.getInt(savedPageKey(_riwaya)) ?? prefs.getInt(lastPageKey(_riwaya)) ?? 1;
    _savedPage = prefs.getInt(savedPageKey(_riwaya));
    _page = saved.clamp(1, MushafData.pageCount).toInt();
    _pc = PageController(initialPage: _page - 1);
    _audio = ref.read(quranAudioProvider.notifier);
    if (widget.withAudio) _audio.activeAyah.addListener(_onActive);
  }

  @override
  void dispose() {
    if (widget.withAudio) _audio.activeAyah.removeListener(_onActive);
    NativeNavGate.release();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _pc.dispose();
    super.dispose();
  }

  void _maybePromptReciter() {
    if (!widget.withAudio || _reciterPrompted) return;
    final selected = ref.read(selectedMoshafProvider(_riwaya));
    final available = ref.read(currentRecitationProvider(_riwaya)).valueOrNull;
    if (selected != null || available == null) return;
    _reciterPrompted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        showReciterPicker(context, _riwaya, showHighlightHint: true);
      }
    });
  }

  void _onActive() {
    final a = _audio.activeAyah.value, data = _data;
    if (a == null) {
      if (mounted && _selected != null) setState(() => _selected = null);
      return;
    }
    if (data == null || !_follow) return;
    final page = data.pageOf(a.sura, a.ayah);
    if (page != null && page != _page) _goToPage(page, auto: true);
  }

  void _goToPage(int page, {bool auto = false, bool animate = true}) {
    if (!_pc.hasClients) return;
    if (auto && animate) {
      _auto = true;
      _pc
          .animateToPage(page - 1, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic)
          .whenComplete(() => _auto = false);
    } else if (auto) {
      _auto = true; // salto automático: no cuenta como que el usuario pasó página
      _pc.jumpToPage(page - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) => _auto = false);
    } else {
      _pc.jumpToPage(page - 1);
    }
  }

  /// Al abrir el modo Audiovisual con un audio ya en marcha (p. ej. empezado en «Solo audio»):
  /// pide los tiempos de esa sura y coloca el Mushaf en la aleya que suena.
  void _syncWithPlayback(MushafData data) {
    if (_synced || !widget.withAudio) return;
    _synced = true;
    final st = ref.read(quranAudioProvider);
    final sura = st.sura;
    if (sura == null || st.recitation?.riwaya != _riwaya) return;
    _audio.ensureTimings(data.surah(sura).ayahCount);
    final a = _audio.activeAyah.value;
    final page = a == null ? null : data.pageOf(a.sura, a.ayah);
    if (page != null && page != _page) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _goToPage(page, auto: true, animate: false);
      });
    }
  }

  void _onPageChanged(int i) {
    setState(() {
      _page = i + 1;
      if (!_auto) _follow = false; // el usuario pasó página: no se le arrastra de vuelta
    });
    ref.read(prefsProvider).setInt(lastPageKey(_riwaya), _page);
  }

  void _toggleChrome() => setState(() => _chrome = !_chrome);

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _play(MushafData data, AyahRef start, {bool single = false}) async {
    final s = QuranStrings.of(context);
    final rec = ref.read(currentRecitationProvider(_riwaya)).valueOrNull;
    if (rec == null) {
      _snack(s.noRecitationLoaded);
      return;
    }
    if (!rec.suras.contains(start.sura)) {
      _snack(s.suraNotAvailable);
      return;
    }
    setState(() => _follow = true);
    await _audio.playAyah(rec, start,
        expectedAyahs: data.surah(start.sura).ayahCount, single: single);
  }

  Future<void> _panelPlay(MushafData data) async {
    final st = ref.read(quranAudioProvider);
    final rec = ref.read(currentRecitationProvider(_riwaya)).valueOrNull;
    if (st.sura != null && st.recitation?.key == rec?.key) {
      setState(() => _follow = true);
      await _audio.togglePlay();
      return;
    }
    await _play(data, _selected ?? data.firstAyahOnPage(_page) ?? const AyahRef(1, 1));
  }

  Future<void> _onAyahTap(MushafData data, AyahRef ref0) async {
    setState(() => _selected = ref0);
    final s = QuranStrings.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text('${data.surah(ref0.sura).name} · ${toArabicDigits(ref0.ayah)}',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: data.riwaya.fontFamily, fontSize: 22)),
          ),
          ListTile(
            leading: const Icon(Icons.play_arrow_rounded),
            title: Text(s.playFromHere),
            onTap: () => Navigator.of(ctx).pop('from'),
          ),
          ListTile(
            leading: const Icon(Icons.looks_one_outlined),
            title: Text(s.playOnly),
            onTap: () => Navigator.of(ctx).pop('single'),
          ),
        ]),
      ),
    );
    if (choice != null && mounted) await _play(data, ref0, single: choice == 'single');
  }

  Future<void> _openIndex(MushafData data, MushafColors colors) async {
    final page = await showSuraIndex(context, data, colors);
    if (page != null) _goToPage(page);
  }

  Future<void> _openGoTo(MushafData data, MushafColors colors) async {
    final names = ref.read(suraNamesProvider).valueOrNull;
    final target = await showGoToAyah(context, data, colors, names);
    if (target == null) return;
    final page = data.pageOf(target.sura, target.ayah);
    if (page == null) return;
    setState(() => _selected = target);
    _goToPage(page);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<Riwaya?>(quranRiwayaProvider, (prev, next) {
      if (next != _riwaya && mounted) context.pop(); // cambió la recitación desde Ajustes
    });
    final night = ref.watch(mushafNightProvider);
    final colors = night ? MushafColors.night : MushafColors.day;
    final async = ref.watch(mushafProvider(_riwaya));
    ref.watch(selectedMoshafProvider(_riwaya));
    ref.watch(currentRecitationProvider(_riwaya));
    _maybePromptReciter();
    final s = QuranStrings.of(context);
    return Scaffold(
      backgroundColor: colors.bg,
      body: async.when(
        loading: () => Center(child: CircularProgressIndicator(color: colors.ornament)),
        error: (e, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(s.loadError, style: TextStyle(color: colors.onChrome)),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => ref.invalidate(mushafProvider(_riwaya)), child: Text(s.retry)),
            TextButton(onPressed: () => context.pop(), child: const Icon(Icons.arrow_back)),
          ]),
        ),
        data: (data) {
          _data = data;
          _syncWithPlayback(data);
          return _body(data, colors, night, s);
        },
      ),
    );
  }

  Widget _body(MushafData data, MushafColors colors, bool night, QuranStrings s) {
    final inset = MediaQuery.paddingOf(context);
    final playing = widget.withAudio ? ref.watch(quranAudioProvider.select((a) => a.playing)) : false;
    final suraName = data.surah(data.suraOnPage(_page)).name;
    return Stack(children: [
      Positioned.fill(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _pc,
            itemCount: MushafData.pageCount,
            onPageChanged: _onPageChanged,
            itemBuilder: (context, i) {
              final page = MushafPageView(
                data: data,
                pageNumber: i + 1,
                colors: colors,
                active: widget.withAudio ? _audio.activeAyah : _noActive,
                selected: _selected,
                onAyahTap: widget.withAudio ? (r) => _onAyahTap(data, r) : null,
                onBlankTap: _toggleChrome,
              );
              final zoomed = InteractiveViewer(
                key: ValueKey('mushaf-page-$i'),
                minScale: 1.0,
                maxScale: 3.0,
                panEnabled: false,
                scaleEnabled: true,
                boundaryMargin: EdgeInsets.zero,
                clipBehavior: Clip.none,
                child: page,
              );
              if (widget.withAudio) return zoomed;
              // Imitación ligera del pliegue de Libros: la transformación usa la
              // posición real del dedo/PageController, no una animación fija.
              return AnimatedBuilder(
                animation: _pc,
                child: zoomed,
                builder: (context, child) {
                  final current = _pc.hasClients ? (_pc.page ?? _page - 1) : (_page - 1).toDouble();
                  final delta = (i - current).clamp(-1.0, 1.0).toDouble();
                  final amount = delta.abs();
                  final matrix = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(delta * 0.16)
                    ..scale(1.0 - amount * 0.045, 1.0, 1.0);
                  return Transform(
                    alignment: delta >= 0 ? Alignment.centerLeft : Alignment.centerRight,
                    transform: matrix,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        child!,
                        // Banda diagonal que nace en la esquina inferior derecha,
                        // como el reverso sombreado de la hoja del vídeo de referencia.
                        IgnorePointer(
                          child: CustomPaint(
                            painter: _PageCurlPainter(progress: delta),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
      // Barra superior
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          ignoring: !_chrome,
          child: AnimatedSlide(
            offset: _chrome ? Offset.zero : const Offset(0, -1),
            duration: const Duration(milliseconds: 220),
            child: AnimatedOpacity(
              opacity: _chrome ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: Container(
                color: colors.chrome,
                padding: EdgeInsets.fromLTRB(4, inset.top + 4, 4, 6),
                child: Row(children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back, color: colors.onChrome),
                    onPressed: () => context.pop(),
                  ),
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(suraName,
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                              fontFamily: data.riwaya.fontFamily, fontSize: 22, color: colors.ornament)),
                      Text('${s.page} ${toArabicDigits(_page)} / ${toArabicDigits(MushafData.pageCount)}',
                          style: TextStyle(fontSize: 11, color: colors.onChrome.withOpacity(0.65))),
                    ]),
                  ),
                  IconButton(
                    tooltip: s.index,
                    icon: Icon(Icons.format_list_numbered, color: colors.onChrome),
                    onPressed: () => _openIndex(data, colors),
                  ),
                  IconButton(
                    tooltip: s.goTo,
                    icon: Icon(Icons.search, color: colors.onChrome),
                    onPressed: () => _openGoTo(data, colors),
                  ),
                  IconButton(
                    tooltip: _savedPage == _page ? s.pageSaved : s.savePage,
                    icon: Icon(
                      _savedPage == _page ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      color: _savedPage == _page ? colors.ornament : colors.onChrome,
                    ),
                    onPressed: () async {
                      setState(() => _savedPage = _page);
                      await ref.read(prefsProvider).setInt(savedPageKey(_riwaya), _page);
                      if (mounted) _snack(s.pageSaved);
                    },
                  ),
                  IconButton(
                    tooltip: night ? s.dayMode : s.nightMode,
                    icon: Icon(night ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                        color: colors.onChrome),
                    onPressed: () => ref.read(mushafNightProvider.notifier).set(!night),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
      if (widget.withAudio)
        Positioned(
          left: 0,
          right: 0,
          bottom: inset.bottom + 22,
          child: Center(
            child: FloatingActionButton(
              heroTag: 'mushaf-audio-play',
              mini: true,
              backgroundColor: colors.ornament,
              foregroundColor: colors.bg,
              onPressed: () => _panelPlay(data),
              child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
            ),
          ),
        ),
      if (widget.withAudio && playing && !_follow)
        Positioned(
          left: 0,
          right: 0,
          bottom: inset.bottom + 150,
          child: Center(
            child: ActionChip(
              avatar: const Icon(Icons.my_location, size: 18),
              label: Text(s.followPlayback),
              onPressed: () {
                setState(() => _follow = true);
                _onActive();
              },
            ),
          ),
        ),
    ]);
  }
}

class _PageCurlPainter extends CustomPainter {
  final double progress;
  const _PageCurlPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final amount = progress.abs().clamp(0.0, 1.0).toDouble();
    if (amount < 0.015) return;
    final edge = size.width * (1.0 - amount);
    final fold = Path()
      ..moveTo(edge, 0)
      ..lineTo(size.width, size.height * amount)
      ..lineTo(size.width, size.height)
      ..lineTo(edge * 0.72, size.height)
      ..close();
    final shade = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.transparent,
          Colors.black.withOpacity(0.10 + amount * 0.18),
          Colors.black.withOpacity(0.34 + amount * 0.22),
          Colors.transparent,
        ],
        stops: const [0.18, 0.46, 0.64, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fold, shade);

    final crease = Paint()
      ..shader = LinearGradient(
        colors: [Colors.transparent, Colors.white.withOpacity(0.20), Colors.transparent],
      ).createShader(Rect.fromLTWH(edge - 22, 0, 44, size.height))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawPath(
      Path()
        ..moveTo(edge, 0)
        ..lineTo(size.width, size.height * amount)
        ..lineTo(size.width, size.height * amount + 3),
      crease,
    );
  }

  @override
  bool shouldRepaint(_PageCurlPainter old) => old.progress != progress;
}

/// Reproductor del modo Audiovisual: recitador, aleya anterior/siguiente, play/pausa y
/// reproducción continua. Avisa si no hay resaltado fiable para ese recitador.
class _AudioPanel extends ConsumerWidget {
  final Riwaya riwaya;
  final MushafColors colors;
  final VoidCallback onPlay;
  const _AudioPanel({required this.riwaya, required this.colors, required this.onPlay});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = QuranStrings.of(context);
    final st = ref.watch(quranAudioProvider);
    final ctrl = ref.read(quranAudioProvider.notifier);
    final rec = ref.watch(currentRecitationProvider(riwaya));
    final name = rec.when(
      data: (r) => r?.reciterName ?? s.noReciters,
      loading: () => '…',
      error: (_, __) => s.recitersError,
    );
    final note = st.error ?? st.timingNote;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: TextButton.icon(
              onPressed: () => showReciterPicker(context, riwaya, showHighlightHint: true),
              icon: Icon(Icons.person_outline, color: colors.ornament, size: 20),
              label: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(name,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(color: colors.onChrome)),
              ),
            ),
          ),
          IconButton(
            tooltip: s.continuous,
            icon: Icon(st.continuous ? Icons.playlist_play : Icons.playlist_remove,
                color: st.continuous ? colors.ornament : colors.onChrome.withOpacity(0.5)),
            onPressed: () => ctrl.setContinuous(!st.continuous),
          ),
          if (st.sura != null)
            IconButton(
              tooltip: s.stop,
              icon: Icon(Icons.stop_circle_outlined, color: colors.onChrome),
              onPressed: ctrl.stop,
            ),
        ]),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: s.prevAyah,
            iconSize: 32,
            icon: Icon(Icons.skip_previous_rounded, color: colors.onChrome),
            onPressed: st.timings == null ? null : () => ctrl.skipAyah(-1),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 64,
            height: 64,
            child: st.loading && !st.playing
                ? Padding(
                    padding: const EdgeInsets.all(18),
                    child: CircularProgressIndicator(strokeWidth: 3, color: colors.ornament))
                : IconButton.filled(
                    tooltip: st.playing ? s.pause : s.play,
                    iconSize: 36,
                    style: IconButton.styleFrom(backgroundColor: colors.ornament, foregroundColor: colors.bg),
                    icon: Icon(st.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                    onPressed: onPlay,
                  ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: s.nextAyah,
            iconSize: 32,
            icon: Icon(Icons.skip_next_rounded, color: colors.onChrome),
            onPressed: st.timings == null ? null : () => ctrl.skipAyah(1),
          ),
        ]),
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(note,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 11.5,
                    color: st.error != null ? Colors.orangeAccent : colors.onChrome.withOpacity(0.65))),
          ),
      ]),
    );
  }
}
