import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/app_info.dart';
import '../../core/habits/habit_strings.dart';
import '../../core/hijri_service.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/glass_nav_bar.dart' show NativeNavGate;
import '../../core/widgets/page_insets.dart';
import '../../l10n/app_localizations.dart';
import '../quran/data/quran_prefs.dart';
import '../quran/ui/quran_strings.dart';
import '../quran/ui/riwaya_picker.dart';

/// Ajustes. Solo opciones que funcionan en esta versión y se aplican al instante:
/// idioma, región, ubicación, método y escuela de cálculo, ajuste por oración,
/// calendario Hijri, tamaño de texto y datos locales.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _name, _lat, _lng;
  late bool _manual;
  double? _dragScale; // vista previa del tamaño de texto mientras se arrastra

  @override
  void initState() {
    super.initState();
    // El overlay ya se oculta y se espera antes de iniciar la navegación a Ajustes.
    final s = ref.read(settingsProvider);
    _name = TextEditingController(text: s.manualName);
    _lat = TextEditingController(text: s.manualLat?.toString() ?? '');
    _lng = TextEditingController(text: s.manualLng?.toString() ?? '');
    _manual = s.useManual;
  }

  @override
  void dispose() {
    NativeNavGate.release();
    _name.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  // ---------- helpers ----------
  String _signed(int v) => v > 0 ? '+$v' : '$v';

  String _methodName(AppLocalizations t, CalculationMethod m) => switch (m) {
        CalculationMethod.muslim_world_league => t.methodMwl,
        CalculationMethod.egyptian => t.methodEgyptian,
        CalculationMethod.karachi => t.methodKarachi,
        CalculationMethod.umm_al_qura => t.methodUmmAlQura,
        CalculationMethod.dubai => t.methodDubai,
        CalculationMethod.qatar => t.methodQatar,
        CalculationMethod.kuwait => t.methodKuwait,
        CalculationMethod.singapore => t.methodSingapore,
        CalculationMethod.turkey => t.methodTurkey,
        CalculationMethod.north_america => t.methodNorthAmerica,
        _ => m.name,
      };

  static const _methods = [
    CalculationMethod.muslim_world_league,
    CalculationMethod.egyptian,
    CalculationMethod.karachi,
    CalculationMethod.umm_al_qura,
    CalculationMethod.dubai,
    CalculationMethod.qatar,
    CalculationMethod.kuwait,
    CalculationMethod.singapore,
    CalculationMethod.turkey,
    CalculationMethod.north_america,
  ];

  ButtonStyle get _segStyle => SegmentedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: AppColors.text2,
        selectedBackgroundColor: AppColors.gold.withOpacity(0.22),
        selectedForegroundColor: AppColors.goldLight,
        side: const BorderSide(color: AppColors.divider),
        textStyle: const TextStyle(fontSize: 13),
      );

  InputDecoration _dec(String label) {
    OutlineInputBorder b(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c),
        );
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: Colors.black.withOpacity(0.25),
      labelStyle: const TextStyle(color: AppColors.text2),
      border: b(AppColors.divider),
      enabledBorder: b(AppColors.divider),
      focusedBorder: b(AppColors.gold),
    );
  }

  Future<void> _pick<T>({
    required String title,
    required List<(T, String)> options,
    required T current,
    required ValueChanged<T> onSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.bg2,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.7),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(title, style: const TextStyle(fontSize: 18, color: AppColors.gold)),
              ),
            ),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final o in options)
                  ListTile(
                    title: Text(o.$2),
                    trailing: o.$1 == current
                        ? const Icon(Icons.check, color: AppColors.gold)
                        : null,
                    onTap: () {
                      onSelected(o.$1);
                      Navigator.pop(c);
                    },
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  void _saveManual(AppLocalizations t) {
    final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
    final ok = lat != null && lng != null && lat.abs() <= 90 && lng.abs() <= 180;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(ok ? t.saved : t.invalidCoords)));
    if (!ok) return;
    final n = ref.read(settingsProvider.notifier);
    n.setManual(_name.text.trim(), lat, lng);
    n.setUseManual(true); // se aplica en el momento: Inicio y Qibla usan estas coordenadas
  }

  Future<void> _confirmDelete(AppLocalizations t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.deleteConfirm),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(settingsProvider.notifier).resetAll();
    ref.invalidate(quranRiwayaProvider); // resetAll vació las preferencias: vuelve a pedir la recitación
    if (mounted) context.go('/onboarding');
  }

  // ---------- piezas de diseño ----------
  Widget _group(String title, List<Widget> children) {
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) items.add(const Divider(height: 1, thickness: 1, color: AppColors.divider));
      items.add(children[i]);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 8, bottom: 8),
          child: Text(title,
              style: const TextStyle(
                  color: AppColors.gold, fontSize: 13, letterSpacing: 0.4, fontWeight: FontWeight.w600)),
        ),
        AppCard(child: Column(children: items)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final lang = Localizations.localeOf(context).languageCode;
    final region = lang == 'ar' ? s.regionNameAr : s.regionName;
    final scale = _dragScale ?? s.textScale;
    final systemScale = MediaQuery.textScalerOf(context).scale(100) / 100 / s.textScale;
    final anyAdjust = s.adjust.any((e) => e != 0);
    final qs = QuranStrings.of(context);
    final riwaya = ref.watch(quranRiwayaProvider);

    final prayers = [(t.fajr, 0), (t.dhuhr, 1), (t.asr, 2), (t.maghrib, 3), (t.isha, 4)];

    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        // El contenido empieza bajo la barra superior y se recorta ahí: al
        // desplazar, nada queda superpuesto al título ni al botón de volver.
        extendBodyBehindAppBar: false,
        appBar: AppBar(title: Text(t.settings)),
        body: ListView(
          padding: pagePadding(context, top: 8, bottom: 40),
          children: [
            // ---- General ----
            _group(t.sectionGeneral, [
              _Block(
                icon: Icons.translate,
                title: t.language,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    showSelectedIcon: false,
                    style: _segStyle,
                    segments: [
                      ButtonSegment(value: 'system', label: _SegText(t.languageSystem)),
                      const ButtonSegment(value: 'es', label: _SegText('Español')),
                      const ButtonSegment(value: 'ar', label: _SegText('العربية')),
                    ],
                    selected: {s.locale?.languageCode ?? 'system'},
                    onSelectionChanged: (v) =>
                        n.setLocale(v.first == 'system' ? null : Locale(v.first)),
                  ),
                ),
              ),
              _Row(
                icon: Icons.public,
                title: t.changeRegion,
                subtitle: [region, s.regionTimezone].where((e) => e.isNotEmpty).join(' · '),
                trailing: const Icon(Icons.chevron_right, color: AppColors.text2),
                onTap: () => context.push('/onboarding?edit=1'),
              ),
            ]),

            // ---- Corán ----
            _group(t.navQuran, [
              _Row(
                icon: Icons.menu_book_outlined,
                title: qs.settingsTitle,
                subtitle: riwaya == null ? qs.settingsNone : (lang == 'ar' ? riwaya.nameAr : riwaya.nameLatin),
                trailing: const Icon(Icons.chevron_right, color: AppColors.text2),
                onTap: () => showRiwayaPicker(context),
              ),
            ]),

            // ---- Ubicación ----
            _group(t.locationSection, [
              _Block(
                icon: Icons.place_outlined,
                title: t.locationSection,
                child: Column(children: [
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      showSelectedIcon: false,
                      style: _segStyle,
                      segments: [
                        ButtonSegment(value: false, label: _SegText(t.locGps)),
                        ButtonSegment(value: true, label: _SegText(t.locManual)),
                      ],
                      selected: {_manual},
                      onSelectionChanged: (v) {
                        setState(() => _manual = v.first);
                        if (!v.first) {
                          n.setUseManual(false);
                        } else if (s.manualLat != null && s.manualLng != null) {
                          n.setUseManual(true); // ya hay coordenadas guardadas: se aplican
                        } // si no, se activa al guardar unas válidas
                      },
                    ),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: !_manual
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 14),
                            child: Column(children: [
                              TextField(controller: _name, decoration: _dec(t.cityName)),
                              const SizedBox(height: 10),
                              Row(children: [
                                Expanded(
                                  child: TextField(
                                    controller: _lat,
                                    keyboardType: const TextInputType.numberWithOptions(
                                        decimal: true, signed: true),
                                    decoration: _dec(t.latitude),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: TextField(
                                    controller: _lng,
                                    keyboardType: const TextInputType.numberWithOptions(
                                        decimal: true, signed: true),
                                    decoration: _dec(t.longitude),
                                  ),
                                ),
                              ]),
                              const SizedBox(height: 8),
                              Text(t.manualHint,
                                  style: const TextStyle(color: AppColors.text2, fontSize: 12)),
                              const SizedBox(height: 12),
                              Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: FilledButton(
                                    onPressed: () => _saveManual(t), child: Text(t.save)),
                              ),
                            ]),
                          ),
                  ),
                ]),
              ),
            ]),

            // ---- Adhan y notificaciones ----
            _group(HabitStrings.of(context).settingsEntry, [
              _Row(
                icon: Icons.notifications_active_outlined,
                title: HabitStrings.of(context).settingsEntry,
                subtitle: HabitStrings.of(context).settingsEntrySub,
                trailing: const Icon(Icons.chevron_right, color: AppColors.text2),
                onTap: () => context.push('/settings/adhan'),
              ),
            ]),

            // ---- Cálculo de oración ----
            _group(t.sectionPrayer, [
              _Row(
                icon: Icons.calculate_outlined,
                title: t.calcMethod,
                subtitle: _methodName(t, s.method),
                trailing: const Icon(Icons.expand_more, color: AppColors.text2),
                onTap: () => _pick<CalculationMethod>(
                  title: t.calcMethod,
                  options: [for (final m in _methods) (m, _methodName(t, m))],
                  current: s.method,
                  onSelected: n.setMethod,
                ),
              ),
              _Row(
                icon: Icons.schedule,
                title: t.asrSchool,
                subtitle: s.madhab == Madhab.hanafi ? t.schoolHanafi : t.schoolShafi,
                trailing: const Icon(Icons.expand_more, color: AppColors.text2),
                onTap: () => _pick<Madhab>(
                  title: t.asrSchool,
                  options: [(Madhab.shafi, t.schoolShafi), (Madhab.hanafi, t.schoolHanafi)],
                  current: s.madhab,
                  onSelected: n.setMadhab,
                ),
              ),
            ]),

            _group(t.prayerAdjust, [
              for (final p in prayers)
                _Row(
                  title: p.$1,
                  trailing: _Stepper(
                    label: t.adjustMinutes(_signed(s.adjust[p.$2])),
                    highlighted: s.adjust[p.$2] != 0,
                    onMinus: s.adjust[p.$2] > -30 ? () => n.setAdjust(p.$2, s.adjust[p.$2] - 1) : null,
                    onPlus: s.adjust[p.$2] < 30 ? () => n.setAdjust(p.$2, s.adjust[p.$2] + 1) : null,
                  ),
                ),
              if (anyAdjust)
                _Row(
                  icon: Icons.restart_alt,
                  title: t.reset,
                  onTap: () {
                    for (var i = 0; i < 5; i++) {
                      n.setAdjust(i, 0);
                    }
                  },
                ),
            ]),

            // ---- Calendario Hijri ----
            _group(t.hijriSection, [
              _Block(
                icon: Icons.calendar_month_outlined,
                title: t.hijriMethod,
                child: SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<HijriMethod>(
                    showSelectedIcon: false,
                    style: _segStyle,
                    segments: [
                      ButtonSegment(
                          value: HijriMethod.ummAlQura, label: _SegText(t.hijriUmmAlQura)),
                      ButtonSegment(value: HijriMethod.civil, label: _SegText(t.hijriCivil)),
                    ],
                    selected: {s.hijriMethod},
                    onSelectionChanged: (v) => n.setHijriMethod(v.first),
                  ),
                ),
              ),
              _Row(
                title: t.hijriAdjust,
                trailing: _Stepper(
                  label: t.adjustDays(_signed(s.hijriAdjust)),
                  highlighted: s.hijriAdjust != 0,
                  onMinus: s.hijriAdjust > -2 ? () => n.setHijriAdjust(s.hijriAdjust - 1) : null,
                  onPlus: s.hijriAdjust < 2 ? () => n.setHijriAdjust(s.hijriAdjust + 1) : null,
                ),
              ),
            ]),

            // ---- Apariencia ----
            _group(t.sectionAppearance, [
              _Block(
                icon: Icons.text_fields,
                title: t.textSize,
                trailing: Text('${(scale * 100).round()}%',
                    style: const TextStyle(color: AppColors.goldLight)),
                child: Column(children: [
                  Row(children: [
                    const Text('A', style: TextStyle(fontSize: 12, color: AppColors.text2)),
                    Expanded(
                      child: Slider(
                        value: scale,
                        min: 0.85,
                        max: 1.4,
                        divisions: 11,
                        label: '${(scale * 100).round()}%',
                        onChanged: (v) => setState(() => _dragScale = v),
                        onChangeEnd: (v) {
                          n.setTextScale(v);
                          setState(() => _dragScale = null);
                        },
                      ),
                    ),
                    const Text('A', style: TextStyle(fontSize: 22, color: AppColors.text2)),
                  ]),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      t.textSample,
                      textScaler: TextScaler.linear(systemScale * scale),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  if ((scale - 1.0).abs() > 0.001)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () {
                          n.setTextScale(1.0);
                          setState(() => _dragScale = null);
                        },
                        child: Text(t.reset),
                      ),
                    ),
                ]),
              ),
            ]),

            // ---- Privacidad y datos ----
            _group(t.privacy, [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Icon(Icons.lock_outline, size: 20, color: AppColors.gold),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t.privacyNote,
                        style: const TextStyle(color: AppColors.text2, fontSize: 13)),
                  ),
                ]),
              ),
              _Row(
                icon: Icons.delete_outline,
                iconColor: Colors.redAccent,
                title: t.deleteData,
                subtitle: t.deleteSubtitle,
                onTap: () => _confirmDelete(t),
              ),
            ]),

            // ---- Información ----
            _group(t.about, [
              _Row(
                icon: Icons.info_outline,
                title: t.appTitle,
                subtitle: 'v$kAppVersion',
                trailing: const Icon(Icons.chevron_right, color: AppColors.text2),
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: t.appTitle,
                  applicationVersion: kAppVersion,
                  applicationLegalese:
                      'Texturas de la Tierra: Solar System Scope, basadas en imágenes de NASA Earth Observatory. '
                      'Fronteras: Natural Earth (geo-countries). Renderizado 3D: three.js (MIT).',
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _SegText extends StatelessWidget {
  final String text;
  const _SegText(this.text);
  @override
  Widget build(BuildContext context) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBox(this.icon, {this.color = AppColors.gold});
  @override
  Widget build(BuildContext context) => Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: color),
      );
}

/// Fila estándar: icono opcional, título, subtítulo y control a la derecha.
class _Row extends StatelessWidget {
  final IconData? icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _Row({
    this.icon,
    this.iconColor = AppColors.gold,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasSub = subtitle != null && subtitle!.isNotEmpty;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          if (icon != null) ...[_IconBox(icon!, color: iconColor), const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 16)),
              if (hasSub)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!,
                      style: const TextStyle(color: AppColors.text2, fontSize: 12)),
                ),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
  }
}

/// Fila con contenido propio debajo del título (selectores, deslizadores, campos).
class _Block extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget? trailing;
  final Widget child;
  const _Block({required this.icon, required this.title, this.trailing, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            _IconBox(icon),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
          const SizedBox(height: 14),
          child,
        ]),
      );
}

class _Stepper extends StatelessWidget {
  final String label;
  final bool highlighted;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  const _Stepper({
    required this.label,
    required this.highlighted,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.remove_circle_outline),
          onPressed: onMinus,
        ),
        SizedBox(
          width: 64,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label,
                maxLines: 1,
                style: TextStyle(
                    color: highlighted ? AppColors.goldLight : AppColors.text,
                    fontWeight: highlighted ? FontWeight.w600 : FontWeight.normal)),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.add_circle_outline),
          onPressed: onPlus,
        ),
      ]);
}
