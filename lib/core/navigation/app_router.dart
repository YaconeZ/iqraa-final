import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/shell_backdrop.dart';
import '../widgets/glass_nav_bar.dart';
import '../widgets/iqra_logo.dart';
import '../../features/home/home_screen.dart';
import '../../features/hijri_calendar/calendar_screen.dart';
import '../../features/qibla/qibla_screen.dart';
import '../../features/placeholder/pending_screen.dart';
import '../../features/quran/domain/quran_mode.dart';
import '../../features/quran/ui/quran_gate.dart';
import '../../features/quran/ui/mushaf_reader_screen.dart';
import '../../features/quran/ui/quran_audio_screen.dart';
import '../../features/quran/ui/quran_player_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/adhan/permissions_setup_screen.dart';
import '../../features/adhan/adhan_settings_screen.dart';
import '../../features/adhan/muezzin_setup_screen.dart';
import '../../features/flower/flower_screen.dart';
import '../habits/habit_strings.dart';
import '../../features/onboarding/earth_onboarding_screen.dart';
import '../settings_provider.dart';

/// Las pantallas con gestos horizontales propios (p. ej. el Corán, en el futuro)
/// ponen esto en false para que el deslizamiento entre secciones no interfiera.
final swipeNavEnabledProvider = StateProvider<bool>((_) => true);

/// El router se crea una vez: si ya hay nombre y región guardados, entra directo a Inicio.
final routerProvider = Provider<GoRouter>(
  (ref) => buildRouter(
    // Primer arranque: permisos → nombre y país (planeta) → elegir muezzin → inicio.
    !permissionsSetupDone(ref.read(prefsProvider))
        ? '/permissions'
        : nextStartRoute(ref.read(prefsProvider), ref.read(settingsProvider).onboarded),
  ),
);

GoRouter buildRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/onboarding',
      builder:
          (_, state) => EarthOnboardingScreen(
            edit: state.uri.queryParameters['edit'] == '1',
          ),
    ),
    GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
    GoRoute(path: '/settings/adhan', builder: (_, __) => const AdhanSettingsScreen()),
    // Menú de bienvenida: elegir muezzin (solo la primera vez).
    GoRoute(path: '/muezzin-setup', builder: (_, __) => const MuezzinSetupScreen()),
    // Permisos del primer arranque.
    GoRoute(path: '/permissions', builder: (_, __) => const PermissionsSetupScreen()),
    // Los tres modos del Corán se abren a pantalla completa, fuera del shell.
    GoRoute(path: '/quran/player', builder: (_, __) => const QuranPlayerScreen()),
    GoRoute(
      path: '/quran/:mode',
      builder: (_, state) => switch (QuranMode.fromPath(state.pathParameters['mode'])) {
        QuranMode.visual => const MushafReaderScreen(withAudio: false),
        QuranMode.audiovisual => const MushafReaderScreen(withAudio: true),
        QuranMode.audio => const QuranAudioScreen(),
      },
    ),
    StatefulShellRoute(
      navigatorContainerBuilder:
          (context, shell, children) => _BranchPager(
            currentIndex: shell.currentIndex,
            children: children,
            onSwiped: (i) => shell.goBranch(i),
          ),
      builder: (context, state, shell) => _Shell(shell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/calendar',
              builder: (_, __) => const CalendarScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/quran',
              builder: (_, __) => const QuranGate(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/hadith',
              builder: (_, __) => const PendingScreen(quran: false),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/qibla', builder: (_, __) => const QiblaScreen()),
          ],
        ),
        // Sexta sección, al final para no alterar el orden ni los índices de las demás.
        StatefulShellBranch(
          routes: [
            GoRoute(path: '/flower', builder: (_, __) => const FlowerScreen()),
          ],
        ),
      ],
    ),
  ],
);

/// Contenedor de las seis secciones: un [PageView] que sigue al dedo y se ajusta con
/// física real al soltar (se puede deslizar entre secciones desde cualquier punto).
///
/// - Todas las secciones siguen vivas, como antes (no pierden desplazamiento ni estado).
/// - Solo la visible tiene los tickers activos (`TickerMode`): los temporizadores y animaciones
///   de las demás (cielo del calendario, brújula, cuenta atrás…) siguen en pausa.
/// - Las secciones fuera de pantalla no se maquetan ni se pintan (las guarda el PageView).
/// - Sin capas de opacidad: solo se desplaza, para no estropear el desenfoque del cristal.
/// - Al pulsar la barra de navegación, la sección entra deslizando con la misma curva y
///   duración que el fundido del fondo.
class _BranchPager extends ConsumerStatefulWidget {
  final int currentIndex;
  final List<Widget> children;
  final ValueChanged<int> onSwiped;
  const _BranchPager({
    required this.currentIndex,
    required this.children,
    required this.onSwiped,
  });

  @override
  ConsumerState<_BranchPager> createState() => _BranchPagerState();
}

class _BranchPagerState extends ConsumerState<_BranchPager> {
  late final PageController _controller =
      PageController(initialPage: widget.currentIndex);

  /// Animaciones lanzadas desde la barra de navegación: mientras dura una, los avisos
  /// intermedios del PageView no son gestos del usuario y se ignoran.
  int _animating = 0;

  /// Tras el primer segundo y medio, las secciones vecinas se construyen ya (en reposo), así el
  /// primer deslizamiento no tiene que construir la página mientras se anima. Al principio no:
  /// el arranque solo construye la sección visible.
  bool _warm = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _warm = true);
    });
  }

  @override
  void didUpdateWidget(covariant _BranchPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _followShell(widget.currentIndex);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// La barra (o el cristal que se arrastra) cambió de sección: la página la sigue.
  Future<void> _followShell(int target) async {
    if (!_controller.hasClients) return;
    final page = _controller.page ?? target.toDouble();
    // Si el cambio nació de un deslizamiento, la página ya va hacia allí por sí sola.
    if (page.round() == target) return;
    final hops = (page.round() - target).abs();
    final extra = (hops - 1).clamp(0, 3).toInt();
    _animating++;
    try {
      await _controller.animateToPage(
        target,
        duration: Duration(milliseconds: 320 + 70 * extra),
        curve: Curves.easeOutCubic,
      );
    } finally {
      _animating--;
    }
  }

  void _onPageChanged(int index) {
    if (_animating > 0) return;
    if (index != widget.currentIndex) widget.onSwiped(index);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref.watch(swipeNavEnabledProvider);
    return PageView.builder(
      controller: _controller,
      allowImplicitScrolling: _warm,
      physics:
          enabled
              ? const PageScrollPhysics()
              : const NeverScrollableScrollPhysics(),
      // Sin estiramiento ni brillo en los extremos: el cristal no se deforma al tirar.
      scrollBehavior: ScrollConfiguration.of(
        context,
      ).copyWith(scrollbars: false, overscroll: false),
      itemCount: widget.children.length,
      onPageChanged: _onPageChanged,
      itemBuilder:
          (context, i) => TickerMode(
            enabled: i == widget.currentIndex,
            child: _KeepAlivePage(
              child: RepaintBoundary(child: widget.children[i]),
            ),
          ),
    );
  }
}

/// Evita que el PageView destruya una sección al salir de pantalla.
class _KeepAlivePage extends StatefulWidget {
  final Widget child;
  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _Shell extends StatelessWidget {
  final StatefulNavigationShell shell;
  const _Shell({required this.shell});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return ShellBackdrop(
      index: shell.currentIndex,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        extendBodyBehindAppBar: true, // el cuerpo ocupa TODA la pantalla (sin franja superior)
        appBar: AppBar(
          centerTitle: true,
          toolbarHeight: 72,
          title: const IqraLogo(), // siempre el logotipo, nunca el nombre escrito
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              tooltip: t.settings,
              onPressed: () async {
                // Ocultar el overlay y esperar a la respuesta nativa antes de
                // comenzar la transición: evita que Liquid Glass parpadee.
                await NativeNavGate.hold();
                if (context.mounted) context.push('/settings');
              },
            ),
          ],
        ),
        // El deslizamiento entre secciones lo gestiona el PageView de [_BranchPager].
        body: shell,
        bottomNavigationBar: GlassNavBar(
          selectedIndex: shell.currentIndex,
          onSelected:
              (i) =>
                  shell.goBranch(i, initialLocation: i == shell.currentIndex),
          items: [
            GlassNavItem(Icons.home_outlined, Icons.home, t.navHome),
            GlassNavItem(
              Icons.calendar_month_outlined,
              Icons.calendar_month,
              t.navCalendar,
            ),
            GlassNavItem(Icons.menu_book_outlined, Icons.menu_book, t.navQuran),
            GlassNavItem(
              Icons.auto_stories_outlined,
              Icons.auto_stories,
              t.navHadith,
            ),
            GlassNavItem(Icons.explore_outlined, Icons.explore, t.navQibla),
            GlassNavItem(Icons.local_florist_outlined, Icons.local_florist, HabitStrings.of(context).navFlower),
          ],
        ),
      ),
    );
  }
}
