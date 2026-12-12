import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/navigation/app_router.dart';
import 'core/settings_provider.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/glass_surface.dart';
import 'features/quran/data/audio_controller.dart' show audioBackgroundReady;
import 'l10n/app_localizations.dart';
import 'features/adhan/adhan_scheduler.dart' show AdhanHost;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Pantalla completa real: la app dibuja bajo la barra de estado y la de navegación del sistema.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
    systemStatusBarContrastEnforced: false,
  ));
  // Arranque en paralelo: antes cada paso esperaba al anterior y el primer fotograma
  // tardaba la suma de todos.
  final prefsFuture = SharedPreferences.getInstance();
  await Future.wait<void>([GlassShader.init(), _initAudioBackground()]);
  final prefs = await prefsFuture;
  // La historia diaria usa Amiri: se pide ya, en segundo plano, para que no
  // haya salto de fuente ni tirón al abrir Inicio.
  GoogleFonts.pendingFonts([GoogleFonts.amiri()]).catchError((_) => <void>[]);
  runApp(
    ProviderScope(
      overrides: [prefsProvider.overrideWithValue(prefs)],
      child: const IslamicApp(),
    ),
  );
}

/// Notificación, pantalla de bloqueo y audio con la pantalla apagada (sección del Corán).
Future<void> _initAudioBackground() async {
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.iqra.iqra.audio',
      androidNotificationChannelName: 'Iqra · Corán',
      androidNotificationOngoing: true,
      androidStopForegroundOnPause: true,
    );
    audioBackgroundReady = true;
  } catch (_) {
    audioBackgroundReady = false; // el audio funciona igual, sin controles del sistema
  }
}

class IslamicApp extends ConsumerWidget {
  const IslamicApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Solo idioma y tamaño de texto afectan a MaterialApp; el resto de ajustes no la reconstruyen.
    final locale = ref.watch(settingsProvider.select((s) => s.locale));
    final textScale = ref.watch(settingsProvider.select((s) => s.textScale));
    return MaterialApp.router(
      title: 'Iqra',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: locale,
      supportedLocales: const [Locale('es'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final system = mq.textScaler.scale(100) / 100;
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(system * textScale)),
          child: AdhanHost(child: child!),
        );
      },
    );
  }
}
