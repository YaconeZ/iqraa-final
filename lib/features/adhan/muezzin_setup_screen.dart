import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_background.dart';
import '../../core/widgets/glass_nav_bar.dart' show NativeNavGate;
import 'adhan_prefs.dart';
import 'muezzin_catalog.dart';
import 'muezzin_store.dart';
import 'setup_strings.dart';

/// Menú de bienvenida (solo la primera vez, tras elegir nombre y país): elegir el Muezzin.
/// Al continuar se descargan sus grabaciones para que suenen sin Internet. Se puede cambiar
/// después en Ajustes › Adhan y notificaciones.
class MuezzinSetupScreen extends ConsumerStatefulWidget {
  const MuezzinSetupScreen({super.key});

  @override
  ConsumerState<MuezzinSetupScreen> createState() => _MuezzinSetupScreenState();
}

class _MuezzinSetupScreenState extends ConsumerState<MuezzinSetupScreen> {
  late String _selected = ref.read(adhanPrefsProvider).muezzin;
  bool _working = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    NativeNavGate.hold(); // sin el cristal líquido de la barra de navegación
  }

  @override
  void dispose() {
    NativeNavGate.release();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() {
      _working = true;
      _failed = false;
    });
    final store = ref.read(muezzinStoreProvider.notifier);
    await store.download(_selected);
    if (!mounted) return;
    final st = ref.read(muezzinStoreProvider)[_selected];
    if (st != null && st.status == MzStatus.ready) {
      _finish();
    } else {
      setState(() {
        _working = false;
        _failed = true;
      });
    }
  }

  Future<void> _finish() async {
    ref.read(adhanPrefsProvider.notifier).setMuezzin(_selected);
    await ref.read(prefsProvider).setBool('adhan.setup_done', true);
    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(settingsProvider.select((s) => s.locale?.languageCode));
    final s = SetupStrings.resolve(lang);
    final store = ref.watch(muezzinStoreProvider);
    final progress = store[_selected]?.progress ?? 0;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return PopScope(
      canPop: false, // es el primer paso: no se sale sin elegir (o continuar sin audio)
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.mosque_outlined, color: AppColors.gold, size: 34),
                        const SizedBox(height: 18),
                        _Bi(s.title, size: 26, weight: FontWeight.w600, color: AppColors.goldLight, center: true),
                        const SizedBox(height: 10),
                        _Bi(s.subtitle, size: 14, color: AppColors.text2, center: true),
                        const SizedBox(height: 26),
                        for (final m in kMuezzins)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _MuezzinTile(
                              muezzin: m,
                              arabicFirst: s.isArabic,
                              selected: m.id == _selected,
                              enabled: !_working,
                              onTap: () => setState(() {
                                _selected = m.id;
                                _failed = false;
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 16 + (bottom > 0 ? 0 : 8)),
                  child: _working
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          _Bi(s.downloading, size: 14, color: AppColors.text, center: true),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: progress == 0 ? null : progress,
                              minHeight: 6,
                              color: AppColors.gold,
                              backgroundColor: AppColors.divider,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _Bi(s.note, size: 12, color: AppColors.text2, center: true),
                        ])
                      : Column(mainAxisSize: MainAxisSize.min, children: [
                          if (_failed) ...[
                            _Bi(s.error, size: 13, color: const Color(0xFFFFB4AB), center: true),
                            const SizedBox(height: 10),
                          ],
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.gold,
                                foregroundColor: AppColors.bg,
                                padding: const EdgeInsets.symmetric(vertical: 15),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              ),
                              onPressed: _continue,
                              child: Text(
                                _failed
                                    ? s.retry.main
                                    : s.cta.main,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                              ),
                            ),
                          ),
                          if (_failed)
                            TextButton(
                              onPressed: _finish,
                              child: Text(s.skip.main,
                                  style: const TextStyle(color: AppColors.text2, fontSize: 13)),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _Bi(s.note, size: 12, color: AppColors.text2, center: true),
                            ),
                        ]),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texto en el idioma elegido (en árabe, con su tipografía, solo si ese es el idioma).
class _Bi extends StatelessWidget {
  final SetupText text;
  final double size;
  final Color color;
  final FontWeight? weight;
  final bool center;
  const _Bi(this.text, {required this.size, required this.color, this.weight, this.center = false});

  @override
  Widget build(BuildContext context) {
    final align = center ? TextAlign.center : TextAlign.start;
    if (text.single) {
      return Text(text.ar,
          textAlign: align,
          textDirection: TextDirection.rtl,
          style: GoogleFonts.amiri(fontSize: size + 3, height: 1.5, color: color, fontWeight: weight));
    }
    return Text(text.main, textAlign: align, style: TextStyle(fontSize: size, height: 1.35, color: color, fontWeight: weight));
  }
}

class _MuezzinTile extends StatelessWidget {
  final Muezzin muezzin;
  final bool arabicFirst, selected, enabled;
  final VoidCallback onTap;
  const _MuezzinTile({
    required this.muezzin,
    required this.arabicFirst,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final arName = GoogleFonts.amiri(fontSize: 20, color: AppColors.text, height: 1.4);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: selected ? const Color(0x26BFDDF4) : const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: selected ? AppColors.gold : AppColors.divider, width: selected ? 1.6 : 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.gold.withAlpha(selected ? 220 : 120)),
                ),
                child: Text(muezzin.initials, style: const TextStyle(color: AppColors.gold, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (arabicFirst)
                    Text(muezzin.nameAr, textDirection: TextDirection.rtl, style: arName)
                  else
                    Text(muezzin.nameEn, style: const TextStyle(color: AppColors.text, fontSize: 15.5, fontWeight: FontWeight.w600)),
                ]),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: selected ? 1 : 0,
                child: const Icon(Icons.check_circle, color: AppColors.gold),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
