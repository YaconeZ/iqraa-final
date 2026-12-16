import 'dart:collection';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/settings_provider.dart';
import '../../core/widgets/glass_nav_bar.dart' show NativeNavGate;
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../adhan/adhan_prefs.dart' show adhanSetupDone;

const _kPort = 8734;

/// Onboarding: nombre -> planeta Tierra 3D -> ventana de cristal con país, hora,
/// zona horaria y fecha -> Continuar -> app.
/// La página (assets/earth) corre en un WebView servido desde un servidor local
/// de la propia app (sin Internet) y avisa a Flutter con el handler `iqraDone`.
class EarthOnboardingScreen extends ConsumerStatefulWidget {
  /// true = reabierto desde Ajustes: salta la pantalla de nombre.
  final bool edit;
  const EarthOnboardingScreen({super.key, this.edit = false});

  @override
  ConsumerState<EarthOnboardingScreen> createState() => _EarthOnboardingScreenState();
}

class _EarthOnboardingScreenState extends ConsumerState<EarthOnboardingScreen> {
  static InAppLocalhostServer? _server;
  late Future<void> _serverReady;
  InAppWebViewController? _web;
  bool _loaded = false;
  bool _failed = false;
  bool _finished = false;
  String? _errorText; // motivo del fallo (se muestra bajo el mensaje de error)
  Timer? _watchdog; // si el planeta no carga a tiempo, se reintenta solo
  int _reloads = 0;

  @override
  void initState() {
    super.initState();
    NativeNavGate.hold();
    _serverReady = _startServer();
  }

  @override
  void dispose() {
    // Libera el puerto y la memoria del servidor local (y del WebView) al salir del onboarding.
    NativeNavGate.release();
    _watchdog?.cancel();
    // El servidor local NO se cierra al salir: cerrarlo y reabrirlo (sobre todo en el primer arranque)
    // dejaba el puerto ocupado y el planeta sin cargar hasta reiniciar la app.
    super.dispose();
  }

  Future<void> _startServer() async {
    _server ??= InAppLocalhostServer(port: _kPort, documentRoot: 'assets/earth/');
    if (!_server!.isRunning()) {
      try {
        await _server!.start();
      } catch (_) {
        // Un intento más: puede que el puerto se esté liberando.
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (!_server!.isRunning()) await _server!.start();
      }
    }
    // Pequeña pausa: en el primer arranque el WebView del sistema aún se está inicializando.
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }

  /// Si la página no termina de cargar (primer arranque, WebView lento…), se recarga sola dos veces
  /// y solo después se muestra el error.
  void _armWatchdog() {
    _watchdog?.cancel();
    _watchdog = Timer(const Duration(seconds: 7), () {
      if (!mounted || _loaded) return;
      if (_reloads < 2) {
        _reloads++;
        _web?.reload();
        _armWatchdog();
      } else {
        setState(() {
          _failed = true;
          _errorText ??= 'Tiempo de espera agotado al cargar el planeta';
        });
      }
    });
  }

  /// Se ejecuta antes que la página: limpia la región anterior y fija (o borra) el nombre.
  String _bootScript(String name) {
    final keepName = widget.edit && name.isNotEmpty;
    return "try{"
        "localStorage.removeItem('iqra.selectedTimezone');"
        "localStorage.removeItem('iqra.selectedCountry');"
        "${keepName ? "localStorage.setItem('iqra.userName',${jsonEncode(name)});" : "localStorage.removeItem('iqra.userName');"}"
        "}catch(e){}";
  }

  void _onDone(List<dynamic> args) {
    if (_finished || args.isEmpty || args.first is! Map) return;
    final m = Map<String, dynamic>.from(args.first as Map);
    String f(String k) => (m[k] ?? '').toString().trim();
    final name = f('name'), tz = f('timezone');
    if (name.isEmpty || tz.isEmpty) return;
    _finished = true;
    ref.read(settingsProvider.notifier).setOnboarding(
          name: name,
          regionName: f('primary'),
          regionNameAr: f('arabic'),
          alpha2: f('alpha2'),
          timezone: tz,
        );
    // Primera vez: tras elegir nombre y país, se elige el muezzin.
    if (mounted) context.go(adhanSetupDone(ref.read(prefsProvider)) ? '/home' : '/muezzin-setup');
    _closeServerLater();
  }

  /// Libera el servidor local y su puerto cuando el onboarding ya terminó (la próxima vez se recrea).
  /// Se cierra con retraso y solo aquí: cerrarlo en cada salida dejaba el puerto ocupado al reentrar.
  static void _closeServerLater() {
    final s = _server;
    Future<void>.delayed(const Duration(seconds: 3), () {
      if (identical(_server, s)) {
        s?.close();
        _server = null;
      }
    });
  }

  void _retry() {
    setState(() {
      _failed = false;
      _loaded = false;
    });
    _web?.reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final name = ref.read(settingsProvider).userName;

    return Scaffold(
      backgroundColor: const Color(0xFF02040A),
      body: SafeArea(
        child: FutureBuilder<void>(
          future: _serverReady,
          builder: (context, snap) {
            if (snap.hasError) return _error(t, '${snap.error}');
            if (snap.connectionState != ConnectionState.done) return _loader();
            return Stack(children: [
              InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri('http://localhost:$_kPort/index.html')),
                initialUserScripts: UnmodifiableListView([
                  UserScript(
                    source: _bootScript(name),
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  ),
                ]),
                initialSettings: InAppWebViewSettings(
                  javaScriptEnabled: true,
                  transparentBackground: false,
                  supportZoom: false,
                  disableContextMenu: true,
                  mediaPlaybackRequiresUserGesture: false,
                  allowsInlineMediaPlayback: true,
                  useHybridComposition: true,
                  disallowOverScroll: true,
                  isInspectable: kDebugMode,
                ),
                onWebViewCreated: (c) {
                  _web = c;
                  c.addJavaScriptHandler(handlerName: 'iqraDone', callback: _onDone);
                  _armWatchdog();
                },
                onLoadStop: (_, __) {
                  _watchdog?.cancel();
                  if (mounted) setState(() => _loaded = true);
                  // Empujón de redibujado: en el primer arranque el lienzo del planeta podía quedar sin medir.
                  Future<void>.delayed(const Duration(milliseconds: 900), () {
                    _web?.evaluateJavascript(source: "try{window.dispatchEvent(new Event('resize'))}catch(e){}");
                  });
                },
                onReceivedError: (_, request, error) {
                  if ((request.isForMainFrame ?? false) && mounted) {
                    setState(() {
                      _failed = true;
                      _errorText = '${error.description}';
                    });
                  }
                },
              ),
              IgnorePointer(
                ignoring: _loaded && !_failed,
                child: AnimatedOpacity(
                  opacity: (_loaded && !_failed) ? 0 : 1,
                  duration: const Duration(milliseconds: 500),
                  child: _failed ? _error(t, _errorText) : _loader(),
                ),
              ),
              if (widget.edit)
                PositionedDirectional(
                  top: 8,
                  start: 8,
                  child: IconButton(
                    icon: const Icon(Icons.close, color: AppColors.text),
                    onPressed: () => context.pop(),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _loader() => const ColoredBox(
        color: Color(0xFF02040A),
        child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
      );

  Widget _error(AppLocalizations t, [String? detail]) => ColoredBox(
        color: const Color(0xFF02040A),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t.regionLoadError, style: const TextStyle(color: AppColors.text)),
            if (detail != null && detail.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Text(detail, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 12)),
              ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                setState(() => _serverReady = _startServer());
                _retry();
              },
              child: Text(t.retry),
            ),
          ]),
        ),
      );
}
