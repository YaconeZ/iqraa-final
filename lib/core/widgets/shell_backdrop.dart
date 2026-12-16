import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'app_background.dart';

/// Fondo a pantalla completa del shell (detrás de la barra superior, el contenido y la
/// barra de navegación). Vive FUERA de las páginas: no se desliza con ellas ni deja
/// franjas vacías, y se funde según la sección activa.
///  - Inicio (0): vídeo.  - Calendario (1): La Meca.  - Qibla (4): imagen.
///  - Resto: fondo base geométrico.
class ShellBackdrop extends StatefulWidget {
  final int index;
  final Widget child;
  const ShellBackdrop({super.key, required this.index, required this.child});

  static const homeIndex = 0;
  static const calendarIndex = 1;
  static const qiblaIndex = 4;
  static const hadithIndex = 3;

  @override
  State<ShellBackdrop> createState() => _ShellBackdropState();
}

class _ShellBackdropState extends State<ShellBackdrop> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decodifica los fondos una sola vez al entrar: cambiar de pestaña ya no
    // provoca un tirón por decodificar la imagen en ese momento.
    if (_precached) return;
    _precached = true;
    precacheImage(const AssetImage('assets/images/calendar_background.jpg'), context);
    precacheImage(const AssetImage('assets/images/qibla_background.png'), context);
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    const homeIndex = ShellBackdrop.homeIndex;
    const calendarIndex = ShellBackdrop.calendarIndex;
    const qiblaIndex = ShellBackdrop.qiblaIndex;
    return AppBackground(
      // Dúas/Hadices conserva el fondo oscuro y sus resplandores, pero sin la
      // estrella geométrica del patrón base.
      showMotif: index != ShellBackdrop.hadithIndex,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _Fade(
            visible: index == homeIndex,
            child: _HomeVideo(active: index == homeIndex),
          ),
          _Fade(visible: index == calendarIndex, child: const _CalendarImage()),
          _Fade(visible: index == qiblaIndex, child: const _QiblaImage()),
          widget.child,
        ],
      ),
    );
  }
}

class _Fade extends StatelessWidget {
  final bool visible;
  final Widget child;
  const _Fade({required this.visible, required this.child});

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: IgnorePointer(
          child: AnimatedOpacity(
            opacity: visible ? 1 : 0,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            child: RepaintBoundary(child: child),
          ),
        ),
      );
}

class _CalendarImage extends StatelessWidget {
  const _CalendarImage();

  @override
  Widget build(BuildContext context) => const Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: AssetImage('assets/images/calendar_background.jpg'),
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
          ColoredBox(color: Color(0x66000000)),
        ],
      );
}

class _QiblaImage extends StatelessWidget {
  const _QiblaImage();

  @override
  Widget build(BuildContext context) => const Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: AssetImage('assets/images/qibla_background.png'),
            fit: BoxFit.cover,
            gaplessPlayback: true,
          ),
          ColoredBox(color: Color(0x66000000)),
        ],
      );
}

/// Vídeo de Inicio. Solo se reproduce cuando Inicio está visible y la app en primer
/// plano (ahorra CPU y batería); al volver, continúa donde estaba.
class _HomeVideo extends StatefulWidget {
  final bool active;
  const _HomeVideo({required this.active});

  @override
  State<_HomeVideo> createState() => _HomeVideoState();
}

class _HomeVideoState extends State<_HomeVideo> with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  bool _ready = false;
  bool _foreground = true;
  bool _initializing = false;
  Timer? _releaseTimer;

  /// Si el usuario se va de Inicio (o de la app) más de este tiempo, se libera el decodificador de
  /// vídeo y su memoria; al volver se recrea en una fracción de segundo (mientras, se ve el fondo base).
  static const _releaseAfter = Duration(seconds: 45);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _sync(); // el vídeo solo se crea si Inicio está a la vista
  }

  void _create() {
    if (_controller != null || _initializing) return;
    _initializing = true;
    final c = VideoPlayerController.asset(
      'assets/video/home_background.mp4',
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = c;
    c.initialize().then((_) {
      _initializing = false;
      if (!mounted || _controller != c) {
        c.dispose();
        return;
      }
      c
        ..setLooping(true)
        ..setVolume(0);
      setState(() => _ready = true);
      _sync();
    }).catchError((_) {
      _initializing = false;
      if (_controller == c) _controller = null;
      c.dispose();
    });
  }

  @override
  void didUpdateWidget(_HomeVideo old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    if (widget.active && _foreground) {
      _releaseTimer?.cancel();
      _releaseTimer = null;
      if (_controller == null) {
        _create();
      } else if (_ready) {
        _controller!.play();
      }
    } else {
      _controller?.pause();
      if (_controller != null) _releaseTimer ??= Timer(_releaseAfter, _release);
    }
  }

  void _release() {
    final c = _controller;
    if (c == null) {
      _releaseTimer = null;
      return;
    }
    if (_initializing) {
      _releaseTimer = Timer(const Duration(seconds: 5), _release); // aún inicializando: se reintenta luego
      return;
    }
    _releaseTimer = null;
    _controller = null;
    _ready = false;
    if (mounted) setState(() {});
    c.dispose();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _releaseTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    // Mientras carga, se ve el fondo base: nunca hay huecos.
    if (!_ready || c == null) return const SizedBox.shrink();
    return RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover, // rellena todo el alto y el ancho, recortando lo que sobre
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: c.value.size.width,
              height: c.value.size.height,
              child: VideoPlayer(c),
            ),
          ),
          ColoredBox(color: Colors.black.withOpacity(0.42)),
        ],
      ),
    );
  }
}
