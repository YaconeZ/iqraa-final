import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/habits/habit_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/page_insets.dart';
import '../adhan/adhan_scheduler.dart' show sunTimesProvider;
import '../adhan/prayer_log_sheet.dart';
import 'flower_engine.dart';
import 'flower_identity.dart';
import 'flower_painter.dart';
import 'flower_provider.dart';
import 'sky.dart';

/// Página de la flor: tierra y planta, nada más. Sin números, gráficos ni tablas.
/// Dos botones discretos: releer el significado de la semilla y ver/confirmar las oraciones de hoy.
class FlowerScreen extends ConsumerStatefulWidget {
  const FlowerScreen({super.key});

  @override
  ConsumerState<FlowerScreen> createState() => _FlowerScreenState();
}

class _FlowerScreenState extends ConsumerState<FlowerScreen> with TickerProviderStateMixin {
  // Los controladores usan este State como vsync: el router los pausa (TickerMode) cuando la
  // página no está visible, así no gastan batería fuera de ella.
  late final AnimationController _ambient = AnimationController(vsync: this, duration: const Duration(seconds: 24));
  late final AnimationController _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  late final AnimationController _plant = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));

  double _fromG = 0, _fromV = 1, _toG = 0, _toV = 1;
  bool _showIntro = false;
  bool _calm = false;
  // Vista previa de etapas (no se guarda): sustituye a los valores reales mientras la hoja está abierta.
  final ValueNotifier<(double, double)?> _override = ValueNotifier<(double, double)?>(null);
  final ValueNotifier<double?> _hour = ValueNotifier<double?>(null); // hora de la vista previa
  Timer? _minute; // refresca el cielo cada medio minuto (también en modo calmado)
  // Reloj de repintado a ~30 fps: la escena es ambiental (balanceo, nubes, destellos) y no necesita 60.
  // El AnimationController sigue yendo a 60 pero solo repinta un fotograma de cada dos: mitad de GPU/CPU.
  final ValueNotifier<int> _frame = ValueNotifier<int>(0);
  int _frameCount = 0;

  @override
  void initState() {
    super.initState();
    final view = ref.read(flowerViewProvider);
    final seen = ref.read(flowerIntroSeenProvider);
    _showIntro = !seen;
    _plant.value = seen ? 1 : 0;
    _toG = view.growth;
    _toV = view.vitality;
    final shown = readShown(ref);
    if (shown != null && ((shown.$1 - _toG).abs() > 0.01 || (shown.$2 - _toV).abs() > 0.001)) {
      // Lo ocurrido desde la última visita se ve crecer, en lugar de aparecer de golpe.
      _fromG = shown.$1;
      _fromV = shown.$2;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _grow.forward(from: 0);
      });
    } else {
      _fromG = _toG;
      _fromV = _toV;
      _grow.value = 1;
    }
    _ambient.addListener(() {
      if ((++_frameCount).isEven) _frame.value = _frameCount;
    });
    _minute = Timer.periodic(const Duration(seconds: 30), (_) {
      // Solo si la página está a la vista: no se despierta la CPU para una pantalla oculta.
      if (mounted && TickerMode.of(context)) {
        ref.invalidate(flowerViewProvider); // el crecimiento avanza con el tiempo: se ve crecer
        setState(() {});
      }
    });
    _grow.addStatusListener((s) {
      if (s == AnimationStatus.completed) writeShown(ref, _toG, _toV);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Movimiento reducido (accesibilidad): sin balanceo ni respiración y sin reloj ambiental.
    _calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_calm) {
      _ambient.stop();
    } else if (!_ambient.isAnimating) {
      _ambient.repeat();
    }
  }

  @override
  void dispose() {
    writeShown(ref, _g, _v);
    _ambient.dispose();
    _grow.dispose();
    _plant.dispose();
    _override.dispose();
    _hour.dispose();
    _frame.dispose();
    _minute?.cancel();
    super.dispose();
  }

  double get _k => Curves.easeInOutCubic.transform(_grow.value);
  double get _g => _fromG + (_toG - _fromG) * _k;
  double get _v => _fromV + (_toV - _fromV) * _k;

  /// Mantener pulsado el icono (i): sliders para ver cómo luce cada etapa y el marchitamiento.
  void _openPreview() {
    final hs = HabitStrings.of(context);
    var g = _g, v = _v;
    var hour = DateTime.now().hour + DateTime.now().minute / 60;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.transparent, // la flor sigue visible mientras se mueven los sliders
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
          decoration: BoxDecoration(
            color: const Color(0xF2080C12),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.divider),
          ),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hs.previewTitle, style: const TextStyle(color: AppColors.goldLight, fontWeight: FontWeight.w600)),
              Text(hs.previewNote, style: const TextStyle(color: AppColors.text2, fontSize: 12)),
              Text(
                'id: ${ref.read(flowerIdentityProvider).valueOrNull?.id ?? '—'}  ·  ${ref.read(flowerIdentityProvider).valueOrNull?.key ?? '—'}',
                style: const TextStyle(color: AppColors.text2, fontSize: 10),
              ),
              const SizedBox(height: 6),
              Text(hs.previewGrowth, style: const TextStyle(color: AppColors.text, fontSize: 13)),
              Slider(
                value: g,
                min: 0,
                max: 100,
                activeColor: AppColors.gold,
                onChanged: (x) {
                  setS(() => g = x);
                  _override.value = (g, v);
                },
              ),
              Text(hs.previewVitality, style: const TextStyle(color: AppColors.text, fontSize: 13)),
              Slider(
                value: v,
                min: 0,
                max: 1,
                activeColor: AppColors.gold,
                onChanged: (x) {
                  setS(() => v = x);
                  _override.value = (g, v);
                },
              ),
              Text(hs.previewHour, style: const TextStyle(color: AppColors.text, fontSize: 13)),
              Slider(
                value: hour,
                min: 0,
                max: 24,
                activeColor: AppColors.gold,
                onChanged: (x) {
                  setS(() => hour = x);
                  _hour.value = x;
                },
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: () => Navigator.pop(ctx), child: Text(hs.previewReset)),
              ),
            ]),
          ),
        ),
      ),
    ).whenComplete(() {
      _override.value = null;
      _hour.value = null;
    });
  }

  void _retarget(FlowerView next) {
    if ((next.growth - _toG).abs() < 0.01 && (next.vitality - _toV).abs() < 0.001) return;
    _fromG = _g;
    _fromV = _v;
    _toG = next.growth;
    _toV = next.vitality;
    _grow.forward(from: 0);
  }

  Future<void> _startJourney() async {
    await markFlowerIntroSeen(ref);
    if (!mounted) return;
    setState(() => _showIntro = false);
    if (_plant.value < 1) _plant.forward();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<FlowerView>(flowerViewProvider, (_, next) => _retarget(next));
    final hs = HabitStrings.of(context);
    final idAsync = ref.watch(flowerIdentityProvider);
    if (idAsync.hasError) debugPrint('Flor: error al crear la identidad: ${idAsync.error}');
    // Si la identidad no pudiera crearse, nunca se deja la página en blanco.
    // Mientras carga (o si falla) se usa una identidad provisional: la escena SIEMPRE se dibuja.
    final identity = idAsync.valueOrNull ?? const FlowerIdentity(colorIds: ['rosa'], kind: PetalGradient.solid);
    final stage = ref.watch(flowerViewProvider.select((v) => v.stage));
    final firstVisit = !ref.watch(flowerIntroSeenProvider);
    final sun = ref.watch(sunTimesProvider);
    final pad = pagePadding(context, top: 6, bottom: 0);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Semantics(
            label: hs.stageLabel(stage.index),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([_grow, _plant, _override, _hour]),
                builder: (_, __) {
                  final o = _override.value;
                  final g = o?.$1 ?? _g, v = o?.$2 ?? _v;
                  return SizedBox.expand(
                    child: CustomPaint(
                      painter: FlowerPainter(
                        growth: g,
                        vitality: v,
                        wilt: wiltFactor(g, v),
                        dead: deadFactor(g, v),
                        riseMin: sun == null ? null : minutesOfDay(sun.sunrise),
                        setMin: sun == null ? null : minutesOfDay(sun.sunset),
                        hourOverride: _hour.value,
                        tick: DateTime.now().minute,
                        plant: _plant.value,
                        identity: identity,
                        time: _ambient,
                        repaintOn: _frame,
                        calm: _calm,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (idAsync.hasError)
          Positioned(
            left: 20,
            right: 20,
            bottom: 140,
            child: Text(
              'Error al crear la identidad de la flor:\n${idAsync.error}',
              style: const TextStyle(color: Color(0xFFFFB4AB), fontSize: 12),
            ),
          ),
        Positioned(
          top: pad.top,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _RoundButton(
                icon: Icons.info_outline,
                tooltip: hs.introTip,
                onTap: () => setState(() => _showIntro = true),
                onLongPress: _openPreview, // oculto: vista previa de las etapas
              ),
              _RoundButton(icon: Icons.checklist_rounded, tooltip: hs.todayTip, onTap: () => showPrayerLogSheet(context)),
            ],
          ),
        ),
        Positioned.fill(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            child: _showIntro
                ? _SeedIntro(
                    key: const ValueKey('intro'),
                    firstVisit: firstVisit,
                    onStart: firstVisit ? _startJourney : () => setState(() => _showIntro = false),
                  )
                : const SizedBox.shrink(key: ValueKey('none')),
          ),
        ),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _RoundButton({required this.icon, required this.tooltip, required this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: const Color(0x66000000),
          shape: const CircleBorder(side: BorderSide(color: Color(0x33BFDDF4))),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Padding(padding: const EdgeInsets.all(9), child: Icon(icon, size: 20, color: AppColors.gold)),
          ),
        ),
      );
}

class _SeedIntro extends StatelessWidget {
  final bool firstVisit;
  final VoidCallback onStart;
  const _SeedIntro({super.key, required this.firstVisit, required this.onStart});

  @override
  Widget build(BuildContext context) {
    final hs = HabitStrings.of(context);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    TextStyle body(double size, {FontWeight? w, Color? c}) => ar
        ? GoogleFonts.amiri(fontSize: size + 3, height: 1.65, color: c ?? AppColors.text, fontWeight: w)
        : TextStyle(fontSize: size, height: 1.5, color: c ?? AppColors.text, fontWeight: w);
    return ColoredBox(
      color: const Color(0xB3000000),
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 40, 22, MediaQuery.paddingOf(context).bottom + 40),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child)),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 22),
                decoration: BoxDecoration(
                  color: const Color(0xF2070A10),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0x40BFDDF4)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.spa_outlined, color: AppColors.gold, size: 30),
                    const SizedBox(height: 16),
                    Text(hs.introLine1, textAlign: TextAlign.center, style: body(18, w: FontWeight.w600, c: AppColors.goldLight)),
                    const SizedBox(height: 14),
                    Text(hs.introLine2, textAlign: TextAlign.center, style: body(15)),
                    const SizedBox(height: 12),
                    Text(hs.introLine3, textAlign: TextAlign.center, style: body(15)),
                    const SizedBox(height: 12),
                    Text(hs.introLine4, textAlign: TextAlign.center, style: body(15, w: FontWeight.w600)),
                    const SizedBox(height: 16),
                    Text(hs.introNote, textAlign: TextAlign.center, style: body(12, c: AppColors.text2)),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.gold,
                          foregroundColor: AppColors.bg,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                        ),
                        onPressed: onStart,
                        child: Text(firstVisit ? hs.introStart : hs.introClose,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
