import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import '../domain/mushaf.dart';
import '../../../core/settings_provider.dart';
import '../domain/recitation.dart';
import '../domain/riwaya.dart';
import 'downloads.dart';
import 'mushaf_repository.dart';
import 'notification_permission.dart';
import 'quran_catalog.dart';
import 'quran_prefs.dart';

/// `true` si el servicio de audio en segundo plano (notificación y pantalla de bloqueo) se
/// inicializó en main(); si no, el audio funciona igual pero sin esos controles del sistema.
bool audioBackgroundReady = false;

enum QuranRepeatMode { off, one, all }

class AudioUiState {
  final Recitation? recitation;
  final int? sura;
  final bool playing, loading, offline, continuous, sleepEndOfSura;
  final Duration duration;
  final QuranRepeatMode repeat;
  final double speed;
  final String? error;

  /// Tiempos por aleya de la sura en curso; `null` si no hay datos fiables (sin resaltado).
  final AyahTimings? timings;
  final String? timingNote;

  const AudioUiState({
    this.recitation,
    this.sura,
    this.playing = false,
    this.loading = false,
    this.offline = false,
    this.continuous = true,
    this.sleepEndOfSura = false,
    this.duration = Duration.zero,
    this.repeat = QuranRepeatMode.off,
    this.speed = 1.0,
    this.error,
    this.timings,
    this.timingNote,
  });

  AudioUiState copyWith({
    Recitation? recitation,
    int? sura,
    bool? playing,
    bool? loading,
    bool? offline,
    bool? continuous,
    bool? sleepEndOfSura,
    Duration? duration,
    QuranRepeatMode? repeat,
    double? speed,
    String? error,
    bool clearError = false,
    AyahTimings? timings,
    bool clearTimings = false,
    String? timingNote,
    bool clearTimingNote = false,
  }) =>
      AudioUiState(
        recitation: recitation ?? this.recitation,
        sura: sura ?? this.sura,
        playing: playing ?? this.playing,
        loading: loading ?? this.loading,
        offline: offline ?? this.offline,
        continuous: continuous ?? this.continuous,
        sleepEndOfSura: sleepEndOfSura ?? this.sleepEndOfSura,
        duration: duration ?? this.duration,
        repeat: repeat ?? this.repeat,
        speed: speed ?? this.speed,
        error: clearError ? null : (error ?? this.error),
        timings: clearTimings ? null : (timings ?? this.timings),
        timingNote: clearTimingNote ? null : (timingNote ?? this.timingNote),
      );
}

/// Un único reproductor para toda la app: lo usan el modo Audiovisual (con resaltado) y el
/// modo Solo audio (tipo podcast). Sigue sonando al cambiar de pantalla y, con el servicio de
/// segundo plano, con la pantalla apagada.
class QuranAudioController extends StateNotifier<AudioUiState> {
  QuranAudioController(this._ref) : super(const AudioUiState()) {
    _wire();
    unawaited(_configureSession());
    // Si el usuario cambia de Warsh a Hafs (o al revés), el audio en curso ya no corresponde.
    _ref.listen<Riwaya?>(quranRiwayaProvider, (prev, next) {
      final cur = state.recitation;
      if (cur != null && next != null && cur.riwaya != next) unawaited(stop());
    });
  }

  final Ref _ref;
  final AudioPlayer _player = AudioPlayer();

  /// Aleya que suena ahora (la del audio, no la que el usuario tocó).
  final ValueNotifier<AyahRef?> activeAyah = ValueNotifier(null);

  /// Tiempo que falta para que el temporizador de apagado pause el audio.
  final ValueNotifier<Duration?> sleepRemaining = ValueNotifier(null);

  late final Stream<Duration> positionStream = _player.createPositionStream(
    minPeriod: const Duration(milliseconds: 80),
    maxPeriod: const Duration(milliseconds: 150),
  );

  final List<StreamSubscription<dynamic>> _subs = [];
  List<int> _queue = const [];
  Duration? _stopAt;
  Timer? _sleepTimer;
  bool _sleepEndOfSura = false;
  bool _completedHandled = false;

  /// `true` cuando se reproduce desde el Mushaf (por aleya); en Solo audio es `false`.
  bool _ayahMode = false;

  /// `true` si se pidió «solo esta aleya»: el límite no se levanta aunque se active la continua.
  bool _single = false;
  int _token = 0;

  void _wire() {
    _subs.add(_player.playerStateStream.listen((s) {
      final loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (state.playing != s.playing || state.loading != loading) {
        state = state.copyWith(playing: s.playing, loading: loading);
      }
      if (s.processingState == ProcessingState.completed) unawaited(_onCompleted());
    }));
    _subs.add(_player.durationStream.listen((d) {
      if (d != null) state = state.copyWith(duration: d);
    }));
    _subs.add(positionStream.listen(_onPosition));
    _subs.add(_player.playbackEventStream.listen((_) {}, onError: (Object e, StackTrace st) {
      state = state.copyWith(
          loading: false, error: 'No se pudo reproducir el audio. Revisa tu conexión.');
    }));
  }

  /// Voz (recitación): pide el foco de audio sin bajar el volumen de otras apps y se pausa ante
  /// llamadas y otras reproducciones; just_audio gestiona la reanudación.
  Future<void> _configureSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
    } catch (_) {}
  }

  void _onPosition(Duration p) {
    final t = state.timings, sura = state.sura;
    if (t != null && sura != null) {
      final a = t.ayahAt(p.inMilliseconds);
      final cur = activeAyah.value;
      if (a != null && (cur == null || cur.sura != sura || cur.ayah != a)) {
        activeAyah.value = AyahRef(sura, a);
      }
      // Sin reproducción continua se para al acabar cada aleya (al reanudar, en la siguiente).
      if (a != null && _ayahMode && !state.continuous && _stopAt == null) _limitToAyah(a, p);
    }
    final stop = _stopAt;
    if (stop != null && p >= stop) {
      _stopAt = null;
      unawaited(_player.pause());
    }
  }

  Future<String> _title(int sura) async {
    try {
      final names = await _ref.read(suraNamesProvider.future);
      if (sura >= 1 && sura <= names.length) return names[sura - 1];
    } catch (_) {}
    return 'Sura $sura';
  }

  /// Reproduce una sura completa (en streaming, o desde el archivo si está descargada).
  Future<void> play(
    Recitation rec,
    int sura, {
    String? title,
    Duration start = Duration.zero,
    Duration? stopAt,
    TimingParse? timings,
    int? expectedAyahs,
    bool ayahMode = false,
    bool single = false,
  }) async {
    final token = ++_token;
    _completedHandled = false;
    _stopAt = stopAt;
    _ayahMode = ayahMode;
    _single = single;
    activeAyah.value = null;
    final local = _ref.read(downloadsProvider.notifier).localPath(rec.moshafId, sura);
    state = state.copyWith(
      recitation: rec,
      sura: sura,
      loading: true,
      offline: local != null,
      duration: Duration.zero,
      clearError: true,
      clearTimings: true,
      clearTimingNote: true,
    );
    if (timings != null) state = state.copyWith(timings: timings.timings, timingNote: timings.problem);
    _queue = rec.suras.toList()..sort();
    try {
      // Android 13+: pide el permiso de notificaciones la primera vez (la reproducción no depende de él).
      await requestNotificationPermissionIfNeeded(_ref.read(prefsProvider));
      if (token != _token) return;
      final name = title ?? await _title(sura);
      final tag = audioBackgroundReady
          ? MediaItem(
              id: '${rec.moshafId}_$sura',
              title: name,
              artist: rec.reciterName,
              album: rec.riwaya.nameAr,
            )
          : null;
      final uri = local != null ? Uri.file(local) : rec.audioUri(sura);
      await _player.setAudioSource(
        AudioSource.uri(uri, tag: tag),
        initialPosition: start > Duration.zero ? start : null,
      );
      if (token != _token) return;
      unawaited(_player.play());
      if (timings == null && expectedAyahs != null) {
        unawaited(_loadTimings(rec, sura, expectedAyahs, token));
      }
    } on PlayerInterruptedException {
      // Otra carga la sustituyó: no es un error.
    } catch (_) {
      if (token == _token && mounted) {
        state = state.copyWith(
          loading: false,
          playing: false,
          error: local == null
              ? 'No se pudo cargar el audio. Revisa tu conexión e inténtalo de nuevo.'
              : 'No se pudo abrir el archivo descargado.',
        );
      }
    }
  }

  Future<void> _loadTimings(Recitation rec, int sura, int expected, int token) async {
    final res = await _ref.read(quranCatalogProvider).timings(rec, sura, expected);
    if (token != _token || !mounted) return;
    state = state.copyWith(timings: res.timings, timingNote: res.problem);
  }

  /// Modo Audiovisual: empieza en una aleya (o solo esa aleya) usando los tiempos de la API.
  Future<void> playAyah(
    Recitation rec,
    AyahRef ref, {
    required int expectedAyahs,
    String? title,
    bool single = false,
  }) async {
    final sameLoaded = state.recitation?.key == rec.key &&
        state.sura == ref.sura &&
        state.error == null &&
        _player.audioSource != null;
    if (!sameLoaded) state = state.copyWith(loading: true, clearError: true);
    final res = await _ref.read(quranCatalogProvider).timings(rec, ref.sura, expectedAyahs);
    if (!mounted) return;
    final span = res.timings?.spanOf(ref.ayah);
    final start = span == null ? Duration.zero : Duration(milliseconds: span.startMs);
    // «Solo esta aleya», o continua desactivada: se para al terminar la aleya.
    final limit = single || !state.continuous;
    final stopAt = (limit && span != null) ? Duration(milliseconds: span.endMs) : null;
    if (sameLoaded) {
      state = state.copyWith(loading: false, timings: res.timings, timingNote: res.problem);
      _ayahMode = true;
      _single = single;
      await _player.seek(start);
      _stopAt = stopAt;
      unawaited(_player.play());
      return;
    }
    await play(rec, ref.sura,
        title: title, start: start, stopAt: stopAt, timings: res, ayahMode: true, single: single);
  }

  Future<void> togglePlay() async {
    if (_player.playing) {
      await _player.pause();
    } else {
      if (_player.processingState == ProcessingState.completed) await _player.seek(Duration.zero);
      unawaited(_player.play());
    }
  }

  Future<void> pause() => _player.pause();

  Future<void> seek(Duration position) async {
    _stopAt = null;
    await _player.seek(position);
  }

  /// Saltar adelante o atrás (±15 s en el reproductor).
  Future<void> skip(Duration delta) async {
    var target = _player.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    final d = state.duration;
    if (d > Duration.zero && target > d) target = d;
    await seek(target);
  }

  /// Aleya siguiente (+1) o anterior (-1), si hay tiempos fiables.
  Future<void> skipAyah(int delta) async {
    final t = state.timings;
    if (t == null) return;
    final cur = activeAyah.value?.ayah ?? 0;
    final span = t.spanOf((cur + delta).clamp(1, t.spans.length).toInt());
    if (span == null) return;
    await seek(Duration(milliseconds: span.startMs));
    if (_ayahMode && !state.continuous) _stopAt = Duration(milliseconds: span.endMs);
    if (!_player.playing) unawaited(_player.play());
  }

  void _limitToAyah(int ayah, Duration now) {
    final span = state.timings?.spanOf(ayah);
    if (span != null && span.endMs > now.inMilliseconds) _stopAt = Duration(milliseconds: span.endMs);
  }

  /// Si el audio empezó en «Solo audio» no hay tiempos cargados; el Mushaf los pide al abrirse.
  Future<void> ensureTimings(int expectedAyahs) async {
    final rec = state.recitation, sura = state.sura;
    if (rec == null || sura == null || state.timings != null || state.timingNote != null) return;
    await _loadTimings(rec, sura, expectedAyahs, _token);
  }

  Future<void> next({bool auto = false}) async {
    final rec = state.recitation, sura = state.sura;
    if (rec == null || sura == null) return;
    final i = _queue.indexOf(sura);
    int? target;
    if (i >= 0 && i + 1 < _queue.length) {
      target = _queue[i + 1];
    } else if (state.repeat == QuranRepeatMode.all && _queue.isNotEmpty) {
      target = _queue.first;
    }
    if (target == null) {
      if (auto) await _player.pause();
      return;
    }
    // Al cambiar automáticamente de sura hay que volver a cargar los tiempos:
    // cada sura tiene sus propios offsets y, sin ellos, el resaltado desaparece.
    int? expectedAyahs;
    if (_ayahMode) {
      try {
        final mushaf = await _ref.read(mushafRepositoryProvider).load(rec.riwaya);
        expectedAyahs = mushaf.surah(target).ayahCount;
      } catch (_) {}
    }
    await play(
      rec,
      target,
      expectedAyahs: expectedAyahs,
      ayahMode: _ayahMode,
      single: _single,
    );
  }

  Future<void> previous() async {
    final rec = state.recitation, sura = state.sura;
    if (rec == null || sura == null) return;
    final i = _queue.indexOf(sura);
    if (_player.position > const Duration(seconds: 3) || i <= 0) {
      await seek(Duration.zero);
    } else {
      await play(rec, _queue[i - 1]);
    }
  }

  Future<void> _onCompleted() async {
    if (_completedHandled) return;
    _completedHandled = true;
    if (_sleepEndOfSura) {
      _cancelSleep();
      await _player.pause();
      return;
    }
    if (!state.continuous) {
      await _player.pause();
      return;
    }
    await next(auto: true);
  }

  Future<void> setRepeat(QuranRepeatMode mode) async {
    state = state.copyWith(repeat: mode);
    await _player.setLoopMode(mode == QuranRepeatMode.one ? LoopMode.one : LoopMode.off);
  }

  Future<void> setSpeed(double speed) async {
    state = state.copyWith(speed: speed);
    await _player.setSpeed(speed);
  }

  void setContinuous(bool v) {
    state = state.copyWith(continuous: v);
    if (!_ayahMode) return;
    if (v) {
      if (!_single) _stopAt = null; // vuelve a sonar seguido
    } else {
      final a = activeAyah.value?.ayah;
      if (a != null) _limitToAyah(a, _player.position);
    }
  }

  // ---- Temporizador de apagado ----

  void setSleepTimer(Duration? d) {
    _cancelSleep();
    if (d == null) return;
    final end = DateTime.now().add(d);
    sleepRemaining.value = d;
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = end.difference(DateTime.now());
      if (left <= Duration.zero) {
        _cancelSleep();
        unawaited(_fadePause());
      } else {
        sleepRemaining.value = left;
      }
    });
  }

  void sleepAtEndOfSura() {
    _cancelSleep();
    _sleepEndOfSura = true;
    state = state.copyWith(sleepEndOfSura: true);
  }

  void _cancelSleep() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepEndOfSura = false;
    if (mounted) {
      sleepRemaining.value = null;
      if (state.sleepEndOfSura) state = state.copyWith(sleepEndOfSura: false);
    }
  }

  Future<void> _fadePause() async {
    for (var i = 9; i >= 0; i--) {
      await _player.setVolume(i / 10);
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    await _player.pause();
    await _player.setVolume(1);
  }

  Future<void> stop() async {
    _token++;
    _stopAt = null;
    activeAyah.value = null;
    _cancelSleep();
    await _player.stop();
    state = AudioUiState(repeat: state.repeat, speed: state.speed, continuous: state.continuous);
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _sleepTimer?.cancel();
    activeAyah.dispose();
    sleepRemaining.dispose();
    unawaited(_player.dispose());
    super.dispose();
  }
}

final quranAudioProvider = StateNotifierProvider<QuranAudioController, AudioUiState>(
  (ref) => QuranAudioController(ref),
);
