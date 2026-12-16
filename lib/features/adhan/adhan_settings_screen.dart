import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/habits/habit_strings.dart';
import '../../core/location_provider.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';
import 'adhan_bridge.dart';
import 'adhan_prefs.dart';
import 'adhan_scheduler.dart';
import 'muezzin_catalog.dart';
import 'muezzin_store.dart';

/// Ciudad y país de la ubicación usada para los horarios (geocodificación inversa; necesita
/// Internet la primera vez y se guarda para no repetirla).
final placeNameProvider = FutureProvider.autoDispose<String?>((ref) async {
  final s = ref.watch(settingsProvider);
  final p = ref.read(prefsProvider);
  if (s.useManual && s.manualLat != null && s.manualLng != null && s.manualName.isNotEmpty) return s.manualName;
  final lat = (s.useManual ? s.manualLat : null) ?? p.getDouble('adhan.lat');
  final lng = (s.useManual ? s.manualLng : null) ?? p.getDouble('adhan.lng');
  if (lat == null || lng == null) return null;
  final key = '${lat.toStringAsFixed(2)},${lng.toStringAsFixed(2)}';
  if (p.getString('adhan.place_key') == key) return p.getString('adhan.place_name');
  try {
    final marks = await placemarkFromCoordinates(lat, lng);
    if (marks.isEmpty) return null;
    final m = marks.first;
    final city = [m.locality, m.subAdministrativeArea, m.administrativeArea].firstWhere((e) => (e ?? '').isNotEmpty, orElse: () => '');
    final name = [city, m.country].where((e) => (e ?? '').isNotEmpty).join(', ');
    if (name.isEmpty) return null;
    await p.setString('adhan.place_key', key);
    await p.setString('adhan.place_name', name);
    return name;
  } catch (_) {
    return null; // sin conexión: se muestran las coordenadas
  }
});

class AdhanSettingsScreen extends ConsumerStatefulWidget {
  const AdhanSettingsScreen({super.key});

  @override
  ConsumerState<AdhanSettingsScreen> createState() => _AdhanSettingsScreenState();
}

class _AdhanSettingsScreenState extends ConsumerState<AdhanSettingsScreen> {
  @override
  void dispose() {
    // Si salimos con una demostración sonando, se corta.
    ref.read(adhanBridgeProvider).stopPreview();
    super.dispose();
  }

  Future<void> _searchCity() async {
    final hs = HabitStrings.of(context);
    final ctrl = TextEditingController();
    final q = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.card,
        title: Text(hs.searchCity),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: hs.searchCityHint),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: Text(hs.searchCityGo))],
      ),
    );
    ctrl.dispose();
    if (q == null || q.trim().isEmpty) return;
    try {
      final locs = await locationFromAddress(q.trim());
      if (locs.isEmpty) throw StateError('vacío');
      final n = ref.read(settingsProvider.notifier);
      n.setManual(q.trim(), locs.first.latitude, locs.first.longitude);
      n.setUseManual(true);
      ref.invalidate(placeNameProvider);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hs.cityNotFound)));
    }
  }

  Future<void> _togglePreview(Muezzin m, String? source) async {
    final hs = HabitStrings.of(context);
    final bridge = ref.read(adhanBridgeProvider);
    final playing = ref.read(previewingProvider);
    if (playing == m.id) {
      await bridge.stopPreview();
      ref.read(previewingProvider.notifier).state = null;
      return;
    }
    if (source == null) return;
    ref.read(previewErrorProvider.notifier).state = false;
    ref.read(previewingProvider.notifier).state = m.id;
    final ok = await bridge.preview(source, ref.read(adhanPrefsProvider).stream);
    if (!ok && mounted) {
      ref.read(previewingProvider.notifier).state = null;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hs.playError)));
    }
  }

  Future<void> _pickAudio(Muezzin m) async {
    final hs = HabitStrings.of(context);
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: false);
      final path = r?.files.single.path;
      if (path == null) return;
      final ok = await ref.read(muezzinStoreProvider.notifier).importFile(m.id, path);
      if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hs.importError)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hs.importError)));
    }
  }

  Future<void> _runTest() async {
    final hs = HabitStrings.of(context);
    final ok = await ref.read(adhanSchedulerProvider).testAdhan();
    if (ok && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(hs.testStarted)));
  }

  String? _sourceFor(String id) {
    final local = ref.read(muezzinStoreProvider.notifier).localPath(id);
    if (local != null) return 'file:$local';
    final url = kMuezzinUrls[id] ?? '';
    return url.isNotEmpty ? 'url:$url' : null;
  }

  Future<void> _pickPrayerMuezzin(int prayer) async {
    final hs = HabitStrings.of(context);
    final prefs = ref.read(adhanPrefsProvider);
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.card,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(hs.muezzinDefault),
            trailing: prefs.perPrayerMuezzin[prayer].isEmpty ? const Icon(Icons.check, color: AppColors.gold) : null,
            onTap: () => Navigator.pop(ctx, ''),
          ),
          for (final m in kMuezzins)
            ListTile(
              title: Text(hs.ar ? m.nameAr : m.nameEn),
              trailing: prefs.perPrayerMuezzin[prayer] == m.id ? const Icon(Icons.check, color: AppColors.gold) : null,
              onTap: () => Navigator.pop(ctx, m.id),
            ),
        ]),
      ),
    );
    if (picked != null) ref.read(adhanPrefsProvider.notifier).setPrayerMuezzin(prayer, picked);
  }

  @override
  Widget build(BuildContext context) {
    final hs = HabitStrings.of(context);
    final t = AppLocalizations.of(context)!;
    final s = ref.watch(settingsProvider);
    final prefs = ref.watch(adhanPrefsProvider);
    final pn = ref.read(adhanPrefsProvider.notifier);
    final store = ref.watch(muezzinStoreProvider);
    final previewing = ref.watch(previewingProvider);
    final place = ref.watch(placeNameProvider).valueOrNull;
    final bridge = ref.read(adhanBridgeProvider);
    final count = ref.read(prefsProvider).getInt('adhan.count') ?? 0;
    final names = [t.fajr, t.dhuhr, t.asr, t.maghrib, t.isha];

    String coords() {
      final lat = s.useManual ? s.manualLat : ref.read(prefsProvider).getDouble('adhan.lat');
      final lng = s.useManual ? s.manualLng : ref.read(prefsProvider).getDouble('adhan.lng');
      return (lat == null || lng == null) ? hs.locUnknown : '${lat.toStringAsFixed(3)}, ${lng.toStringAsFixed(3)}';
    }

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: Text(hs.settingsEntry)),
        body: ListView(
          padding: pagePadding(context, top: 8, bottom: 40),
          children: [
            if (!bridge.supported) _Note(hs.androidOnly),
            if (bridge.supported && _sourceFor(prefs.muezzin) == null) _Note(hs.warnNoAudio),

            // ---- Ubicación ----
            _Section(hs.secLocation, [
              _Tile(
                icon: Icons.place_outlined,
                title: place ?? coords(),
                subtitle: s.useManual ? hs.locManual : hs.locGps,
              ),
              _Tile(icon: Icons.search, title: hs.searchCity, trailing: const Icon(Icons.chevron_right, color: AppColors.text2), onTap: _searchCity),
              if (s.useManual)
                _Tile(icon: Icons.my_location, title: hs.useGps, onTap: () => ref.read(settingsProvider.notifier).setUseManual(false)),
              _Tile(
                icon: Icons.refresh,
                title: hs.refreshNow,
                subtitle: hs.scheduledSummary(count),
                onTap: () async {
                  await ref.read(adhanSchedulerProvider).sync(force: true);
                  if (mounted) setState(() {});
                },
              ),
              _Tile(
                icon: Icons.calculate_outlined,
                title: hs.methodRow,
                subtitle: '${s.method.name.replaceAll('_', ' ')} · ${s.madhab.name} — ${hs.methodRowSub}',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ]),

            // ---- Adhan por oración ----
            _Section(hs.secAdhan, [
              for (var i = 0; i < 5; i++)
                _Tile(
                  title: names[i],
                  subtitle: prefs.perPrayer ? (prefs.perPrayerMuezzin[i].isEmpty ? hs.muezzinDefault : muezzinById(prefs.perPrayerMuezzin[i]).nameEn) : null,
                  onTap: prefs.perPrayer ? () => _pickPrayerMuezzin(i) : null,
                  trailing: Switch(value: prefs.adhanOn[i], onChanged: (v) => pn.setAdhanOn(i, v)),
                ),
              _Tile(
                icon: Icons.record_voice_over_outlined,
                title: hs.perPrayerMuezzin,
                trailing: Switch(value: prefs.perPrayer, onChanged: pn.setPerPrayer),
              ),
            ]),

            // ---- Muezzin ----
            _Section(hs.secMuezzin, [
              for (final m in kMuezzins)
                _MuezzinCard(
                  muezzin: m,
                  state: store[m.id] ?? const MzState(),
                  selected: prefs.muezzin == m.id,
                  playing: previewing == m.id,
                  onSelect: () {
                    pn.setMuezzin(m.id);
                    // Al elegir un muezzin se descargan sus grabaciones para que suenen sin Internet.
                    final st = store[m.id];
                    if (st == null || (st.status != MzStatus.ready && st.status != MzStatus.downloading)) {
                      ref.read(muezzinStoreProvider.notifier).download(m.id);
                    }
                  },
                  onPlay: () => _togglePreview(m, _sourceFor(m.id)),
                  canPlay: _sourceFor(m.id) != null,
                  onImport: () => _pickAudio(m),
                  onDownload: () => ref.read(muezzinStoreProvider.notifier).download(m.id),
                  onDelete: () => ref.read(muezzinStoreProvider.notifier).delete(m.id),
                ),
            ]),

            // ---- Probar ----
            if (bridge.supported)
              _Section(hs.secTest, [
                _Tile(
                  icon: Icons.play_circle_outline,
                  title: hs.testTitle,
                  subtitle: hs.testSub,
                  trailing: const Icon(Icons.chevron_right, color: AppColors.text2),
                  onTap: _runTest,
                ),
              ]),

            // ---- Seguimiento ----
            _Section(hs.secFollow, [
              _Tile(
                icon: Icons.notifications_active_outlined,
                title: hs.followToggle,
                subtitle: hs.followToggleSub,
                trailing: Switch(value: prefs.followUp, onChanged: pn.setFollowUp),
              ),
            ]),

            // ---- Audio ----
            _Section(hs.secAudio, [
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(hs.audioChannel, style: const TextStyle(color: AppColors.text)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: 'alarm', label: Text(hs.streamAlarm)),
                        ButtonSegment(value: 'media', label: Text(hs.streamMedia)),
                        ButtonSegment(value: 'notification', label: Text(hs.streamNotification)),
                      ],
                      selected: {prefs.stream},
                      onSelectionChanged: (v) => pn.setStream(v.first),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(hs.audioNote, style: const TextStyle(color: AppColors.text2, fontSize: 12, height: 1.4)),
                ]),
              ),
            ]),

            // ---- Permisos ----
            if (bridge.supported) _PermissionsCard(),
            _Note(hs.audioCredit),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ piezas

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section(this.title, this.children);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(title, style: const TextStyle(color: AppColors.gold, fontSize: 13, letterSpacing: 0.4, fontWeight: FontWeight.w600)),
          ),
          AppCard(child: Column(children: children)),
        ]),
      );
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(text, style: const TextStyle(color: AppColors.text2, fontSize: 13)));
}

class _Tile extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _Tile({this.icon, required this.title, this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, size: 20, color: AppColors.gold), const SizedBox(width: 12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: AppColors.text, fontSize: 15)),
                if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: const TextStyle(color: AppColors.text2, fontSize: 12, height: 1.3))),
              ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      );
}

class _MuezzinCard extends StatelessWidget {
  final Muezzin muezzin;
  final MzState state;
  final bool selected, playing, canPlay;
  final VoidCallback onSelect, onPlay, onDownload, onDelete, onImport;
  const _MuezzinCard({
    required this.muezzin,
    required this.state,
    required this.selected,
    required this.playing,
    required this.canPlay,
    required this.onSelect,
    required this.onPlay,
    required this.onDownload,
    required this.onDelete,
    required this.onImport,
  });

  @override
  Widget build(BuildContext context) {
    final hs = HabitStrings.of(context);
    final String status;
    switch (state.status) {
      case MzStatus.ready:
        status = '${hs.downloaded} · ${(state.bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
      case MzStatus.downloading:
        status = '${(state.progress * 100).round()} %';
      case MzStatus.error:
        status = hs.downloadError;
      case MzStatus.idle:
        status = state.hasSource ? hs.needsConnection : hs.noSource;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.gold.withAlpha(140))),
            child: Text(muezzin.initials, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hs.ar ? muezzin.nameAr : muezzin.nameEn, style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(status, style: const TextStyle(color: AppColors.text2, fontSize: 12, height: 1.3)),
            ]),
          ),
        ]),
        if (state.status == MzStatus.downloading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(value: state.progress == 0 ? null : state.progress, color: AppColors.gold, backgroundColor: AppColors.divider),
          ),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 2, children: [
          TextButton.icon(
            onPressed: canPlay ? onPlay : null,
            icon: Icon(playing ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
            label: Text(playing ? hs.stop : hs.play),
          ),
          selected
              ? Chip(
                  avatar: const Icon(Icons.check, size: 16, color: AppColors.gold),
                  label: Text(hs.selected),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.transparent,
                  side: const BorderSide(color: AppColors.divider),
                )
              : OutlinedButton(onPressed: onSelect, child: Text(hs.select)),
          if (state.status != MzStatus.downloading)
            TextButton.icon(
              onPressed: onImport,
              icon: const Icon(Icons.folder_open_outlined, size: 18),
              label: Text(state.status == MzStatus.ready ? hs.replaceAudio : hs.importAudio),
            ),
          if (state.status == MzStatus.ready)
            TextButton.icon(onPressed: onDelete, icon: const Icon(Icons.delete_outline, size: 18), label: Text(hs.delete))
          else if (state.status != MzStatus.downloading && state.hasSource)
            TextButton.icon(onPressed: onDownload, icon: const Icon(Icons.download_rounded, size: 18), label: Text(hs.download)),
        ]),
      ]),
    );
  }
}

/// Estado de los permisos que Android exige para que el Adhan suene con la app cerrada.
class _PermissionsCard extends ConsumerStatefulWidget {
  @override
  ConsumerState<_PermissionsCard> createState() => _PermissionsCardState();
}

class _PermissionsCardState extends ConsumerState<_PermissionsCard> with WidgetsBindingObserver {
  NativeStatus? _st;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      ref.read(adhanSchedulerProvider).sync(force: true); // el permiso pudo cambiar cómo se programan
    }
  }

  Future<void> _load() async {
    final st = await ref.read(adhanBridgeProvider).status();
    if (mounted) setState(() => _st = st);
  }

  @override
  Widget build(BuildContext context) {
    final hs = HabitStrings.of(context);
    final bridge = ref.read(adhanBridgeProvider);
    final st = _st;
    if (st == null) return const SizedBox.shrink();
    Widget row(IconData icon, String title, bool ok, Future<void> Function() fix) => _Tile(
          icon: icon,
          title: title,
          subtitle: ok ? hs.permGranted : hs.permMissing,
          trailing: ok ? const Icon(Icons.check_circle_outline, color: AppColors.gold) : TextButton(onPressed: () async { await fix(); _load(); }, child: Text(hs.permFix)),
        );
    return _Section(hs.secPermissions, [
      row(Icons.notifications_outlined, hs.permNotifications, st.notificationsAllowed, () async {
        final r = await Permission.notification.request();
        if (!r.isGranted) await bridge.openNotificationSettings();
      }),
      row(Icons.alarm_on_outlined, hs.permExact, st.exactAllowed, bridge.openExactAlarmSettings),
      row(Icons.screen_lock_portrait_outlined, hs.permFullScreen, st.fullScreenAllowed, bridge.openFullScreenSettings),
      row(Icons.layers_outlined, hs.permOverlay, st.overlayAllowed, bridge.openOverlaySettings),
      row(Icons.battery_charging_full_outlined, hs.permBattery, st.batteryUnrestricted, bridge.openBatterySettings),
      Padding(padding: const EdgeInsets.fromLTRB(14, 4, 14, 12), child: Text(hs.permNote, style: const TextStyle(color: AppColors.text2, fontSize: 12, height: 1.4))),
    ]);
  }
}
