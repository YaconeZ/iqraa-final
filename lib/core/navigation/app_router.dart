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
import '../../features/onboarding/earth_onboarding_screen.dart';
import '../settings_provider.dart';

/// Las pantallas con gestos horizontales propios (p. ej. el Corán, en el futuro)
/// ponen esto en false para que el deslizamiento entre secciones no interfiera.
final swipeNavEnabledProvider = StateProvider<bool>((_) => true);

/// El router se crea una vez: si ya hay nombre y región guardados, entra directo a Inicio.
final routerProvider = Provider<GoRouter>(
  (ref) => buildRouter(
    ref.read(settingsProvider).onboarded ? '/home' : '/onboarding',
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
          (context, shell, children) => _BranchStack(
            currentIndex: shell.currentIndex,
            children: children,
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
      ],
    ),
  ],
);

/// Mantiene vivas todas las secciones y desliza suavemente la que entra.
/// Sin capas de opacidad, para no estropear el desenfoque del cristal.
class _BranchStack extends StatelessWidget {
  final int currentIndex;
  final List<Widget> children;
  const _BranchStack({required this.currentIndex, required this.children});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          Offstage(
            offstage: i != currentIndex,
            child: TickerMode(
              enabled: i == currentIndex,
              child: AnimatedSlide(
                // Inactiva: parada a un lado (sin animar). Al activarse, entra deslizando.
                offset:
                    i == currentIndex
                        ? Offset.zero
                        : Offset(
                          (i < currentIndex ? -0.08 : 0.08) * (rtl ? -1 : 1),
                          0,
                        ),
                duration:
                    i == currentIndex
                        ? const Duration(milliseconds: 320)
                        : Duration.zero,
                curve: Curves.easeOutCubic,
                child: RepaintBoundary(child: children[i]),
              ),
            ),
          ),
      ],
    );
  }
}

class _Shell extends ConsumerWidget {
  final StatefulNavigationShell shell;
  const _Shell({required this.shell});

  void _swipe(BuildContext context, WidgetRef ref, DragEndDetails d) {
    // El calendario tiene su propio gesto para cambiar de mes; el shell no
    // debe interpretarlo también como un cambio de sección.
    if (shell.currentIndex == 1) return;
    if (!ref.read(swipeNavEnabledProvider)) return;
    final v = d.primaryVelocity ?? 0;
    if (v.abs() < 400) return;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final forward = rtl ? v > 0 : v < 0;
    final next = (shell.currentIndex + (forward ? 1 : -1)).clamp(0, 4);
    if (next != shell.currentIndex) shell.goBranch(next);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (d) => _swipe(context, ref, d),
          child: shell,
        ),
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
          ],
        ),
      ),
    );
  }
}
