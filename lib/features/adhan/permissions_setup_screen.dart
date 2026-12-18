import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/glass_nav_bar.dart' show NativeNavGate;
import 'adhan_bridge.dart';
import 'adhan_prefs.dart';
import 'setup_strings.dart';

/// ¿Ya pasó el usuario por la pantalla de permisos del primer arranque?
bool permissionsSetupDone(SharedPreferences p) => p.getBool('perms.setup_done') ?? false;

/// Siguiente pantalla del arranque: permisos → nombre y país (planeta) → elegir muezzin → inicio.
String nextStartRoute(SharedPreferences p, bool onboarded) =>
    onboarded ? (adhanSetupDone(p) ? '/home' : '/muezzin-setup') : '/onboarding';

enum _Perm { location, notifications, exact, fullScreen, overlay, battery }

/// Pantalla de permisos del primer arranque. Los pide uno tras otro: ubicación y notificaciones
/// con su diálogo; las alarmas exactas, la pantalla sobre el bloqueo y la batería abren la pantalla
/// de Android correspondiente y esperan a que el usuario vuelva.
class PermissionsSetupScreen extends ConsumerStatefulWidget {
  const PermissionsSetupScreen({super.key});

  @override
  ConsumerState<PermissionsSetupScreen> createState() => _PermissionsSetupScreenState();
}

class _PermissionsSetupScreenState extends ConsumerState<PermissionsSetupScreen> with WidgetsBindingObserver {
  final Map<_Perm, bool> _ok = {};
  _Perm? _current;
  bool _busy = false;
  bool _done = false;
  bool _wentAway = false;
  Completer<void>? _back;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    NativeNavGate.hold(); // sin el cristal líquido de la barra de navegación
    _refresh();
  }

  @override
  void dispose() {
    _back = null;
    NativeNavGate.release();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _wentAway = true;
    if (state == AppLifecycleState.resumed && _wentAway) {
      _wentAway = false;
      final back = _back;
      if (back != null && !back.isCompleted) {
        back.complete(); // el usuario volvió de la pantalla de ajustes de Android
      } else if (mounted && !_busy) {
        unawaited(_refresh());
      }
    } else if (state == AppLifecycleState.resumed && mounted && !_busy) {
      unawaited(_refresh());
    }
  }

  List<_Perm> get _perms => [
        _Perm.location,
        _Perm.notifications,
        if (ref.read(adhanBridgeProvider).supported) ...[_Perm.exact, _Perm.fullScreen, _Perm.overlay, _Perm.battery],
      ];

  Future<void> _refresh() async {
    final bridge = ref.read(adhanBridgeProvider);
    final next = <_Perm, bool>{};
    try {
      final p = await Geolocator.checkPermission();
      next[_Perm.location] = p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {
      next[_Perm.location] = false;
    }
    try {
      next[_Perm.notifications] = await Permission.notification.isGranted;
    } catch (_) {
      next[_Perm.notifications] = false;
    }
    if (bridge.supported) {
      final st = await bridge.status();
      next[_Perm.exact] = st.exactAllowed;
      next[_Perm.fullScreen] = st.fullScreenAllowed;
      next[_Perm.overlay] = st.overlayAllowed;
      next[_Perm.battery] = st.batteryUnrestricted;
      next[_Perm.notifications] = next[_Perm.notifications]! || st.notificationsAllowed;
    }
    if (mounted) setState(() => _ok..clear()..addAll(next));
  }

  /// Abre una pantalla de Android y espera a que el usuario vuelva a la app.
  Future<void> _openAndWait(Future<void> Function() open) async {
    _wentAway = false;
    final c = Completer<void>();
    _back = c;
    try {
      await open();
      // Algunos fabricantes muestran estos ajustes como diálogo y no envían
      // paused/resumed de forma fiable. Nunca dejamos bloqueado el flujo.
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (_wentAway && !c.isCompleted) {
        await c.future.timeout(const Duration(seconds: 45), onTimeout: () {});
      }
    } finally {
      if (identical(_back, c)) _back = null;
      if (mounted) await _refresh();
    }
  }

  Future<void> _allowAll() async {
    setState(() => _busy = true);
    final bridge = ref.read(adhanBridgeProvider);

    setState(() => _current = _Perm.location);
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    } catch (_) {}
    await _refresh();

    setState(() => _current = _Perm.notifications);
    try {
      if (!await Permission.notification.isGranted) await Permission.notification.request();
    } catch (_) {}
    await _refresh();

    if (bridge.supported) {
      var st = await bridge.status();
      if (!st.exactAllowed && mounted) {
        setState(() => _current = _Perm.exact);
        await _openAndWait(bridge.openExactAlarmSettings);
      }
      st = await bridge.status();
      if (!st.fullScreenAllowed && mounted) {
        setState(() => _current = _Perm.fullScreen);
        await _openAndWait(bridge.openFullScreenSettings);
      }
      st = await bridge.status();
      if (!st.overlayAllowed && mounted) {
        setState(() => _current = _Perm.overlay);
        await _openAndWait(bridge.openOverlaySettings);
      }
      st = await bridge.status();
      if (!st.batteryUnrestricted && mounted) {
        setState(() => _current = _Perm.battery);
        await _openAndWait(bridge.openBatterySettings);
      }
    }
    await ref.read(prefsProvider).setBool('adhan.perm_asked', true);
    if (mounted) {
      setState(() {
        _busy = false;
        _current = null;
        _done = true;
      });
    }
  }

  Future<void> _finish() async {
    final p = ref.read(prefsProvider);
    await p.setBool('perms.setup_done', true);
    await p.setBool('adhan.perm_asked', true);
    if (!mounted) return;
    context.go(nextStartRoute(p, ref.read(settingsProvider).onboarded));
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(settingsProvider.select((s) => s.locale?.languageCode));
    final s = PermissionStrings.resolve(lang);
    TextStyle body(double size, Color c, {FontWeight? w}) => s.isArabic
        ? GoogleFonts.amiri(fontSize: size + 3, height: 1.5, color: c, fontWeight: w)
        : TextStyle(fontSize: size, height: 1.35, color: c, fontWeight: w);

    ({IconData icon, String title, String why}) info(_Perm p) => switch (p) {
          _Perm.location => (icon: Icons.place_outlined, title: s.locationTitle, why: s.locationWhy),
          _Perm.notifications => (icon: Icons.notifications_outlined, title: s.notificationsTitle, why: s.notificationsWhy),
          _Perm.exact => (icon: Icons.alarm_on_outlined, title: s.exactTitle, why: s.exactWhy),
          _Perm.fullScreen => (icon: Icons.screen_lock_portrait_outlined, title: s.fullTitle, why: s.fullWhy),
          _Perm.overlay => (icon: Icons.layers_outlined, title: s.overlayTitle, why: s.overlayWhy),
          _Perm.battery => (icon: Icons.battery_charging_full_outlined, title: s.batteryTitle, why: s.batteryWhy),
        };
    final special = _current == _Perm.exact || _current == _Perm.fullScreen || _current == _Perm.overlay || _current == _Perm.battery;

    return PopScope(
      canPop: false,
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Icon(Icons.verified_user_outlined, color: AppColors.gold, size: 34),
                    const SizedBox(height: 18),
                    Text(s.title, textAlign: TextAlign.center, style: body(26, AppColors.goldLight, w: FontWeight.w600)),
                    const SizedBox(height: 10),
                    Text(s.subtitle, textAlign: TextAlign.center, style: body(14, AppColors.text2)),
                    const SizedBox(height: 24),
                    for (final p in _perms)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: _current == p ? const Color(0x26BFDDF4) : const Color(0x0FFFFFFF),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: _current == p ? AppColors.gold : AppColors.divider),
                        ),
                        child: Row(children: [
                          Icon(info(p).icon, color: AppColors.gold, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(info(p).title, style: body(15, AppColors.text, w: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text(info(p).why, style: body(12, AppColors.text2)),
                            ]),
                          ),
                          const SizedBox(width: 8),
                          if (_current == p && _busy)
                            const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold))
                          else
                            Icon(_ok[p] == true ? Icons.check_circle : Icons.radio_button_unchecked,
                                color: _ok[p] == true ? AppColors.gold : AppColors.text2, size: 22),
                        ]),
                      ),
                  ]),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (special) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s.hint, textAlign: TextAlign.center, style: body(12, AppColors.text2))),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gold,
                        foregroundColor: AppColors.bg,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                      onPressed: _busy ? null : (_done ? _finish : _allowAll),
                      child: Text(_done ? s.cont : s.allow, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    ),
                  ),
                  if (!_done && !_busy) TextButton(onPressed: _finish, child: Text(s.later, style: const TextStyle(color: AppColors.text2, fontSize: 13))),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
