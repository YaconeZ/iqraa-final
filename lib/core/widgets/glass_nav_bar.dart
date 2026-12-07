import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

class GlassNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label; // solo para accesibilidad (lectores de pantalla)
  const GlassNavItem(this.icon, this.selectedIcon, this.label);
}

const _navigationChannel = MethodChannel('iqra/liquid_glass');

Future<void> setNativeNavigationVisible(bool visible) => _navigationChannel
    .invokeMethod<void>('setNavigationVisible', {'visible': visible})
    .catchError((_) {});

/// Cuenta las pantallas que se superponen al shell (Ajustes, Onboarding). El cristal
/// nativo de la barra solo se ve cuando no hay ninguna: así queda bien aunque se salga
/// de Ajustes con `go` (borrar datos, cambiar región) en vez de con `pop`.
class NativeNavGate {
  static int _holds = 0;
  static Future<void> hold() {
    _holds++;
    return _apply();
  }

  static Future<void> release() {
    if (_holds > 0) _holds--;
    return _apply();
  }

  static Future<void> _apply() => setNativeNavigationVisible(_holds == 0);
}

/// Barra de navegación transparente: el cristal real lo dibuja el
/// AndroidLiquidGlassView nativo por encima de este contenido.
class GlassNavBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<GlassNavItem> items;

  const GlassNavBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar> {
  static const _channel = _navigationChannel;
  int? _lastIndex;
  int? _lastCount;
  bool? _lastRtl;

  void _syncSelection(int index, int count, bool rtl) {
    if (_lastIndex == index && _lastCount == count && _lastRtl == rtl) return;
    _lastIndex = index;
    _lastCount = count;
    _lastRtl = rtl;
    _channel
        .invokeMethod<void>('setSelectedIndex', {
          'index': index,
          'count': count,
          'rtl': rtl,
        })
        .catchError((_) {});
  }

  void _syncDrag({
    required bool active,
    required double position,
    required int count,
    required bool rtl,
  }) {
    _channel
        .invokeMethod<void>('setLensDrag', {
          'active': active,
          'position': position.clamp(0.0, 1.0),
          'count': count,
          'rtl': rtl,
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items.length;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    _syncSelection(widget.selectedIndex, n, rtl);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        child: SizedBox(
          height: 60,
          child: LayoutBuilder(
            builder: (context, box) {
              final itemWidth = box.maxWidth / n;

              int indexAt(double x) {
                final slot = (x / itemWidth).floor().clamp(0, n - 1);
                return rtl ? n - 1 - slot : slot;
              }

              void follow(double x) {
                final localX = x.clamp(0.0, box.maxWidth);
                _syncDrag(
                  active: true,
                  position: box.maxWidth == 0 ? 0 : localX / box.maxWidth,
                  count: n,
                  rtl: rtl,
                );
                final index = indexAt(localX);
                if (index != widget.selectedIndex) {
                  HapticFeedback.selectionClick();
                  widget.onSelected(index);
                }
              }

              void endDrag() => _syncDrag(active: false, position: 0, count: n, rtl: rtl);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp:
                    (details) =>
                        widget.onSelected(indexAt(details.localPosition.dx)),
                onLongPressStart: (details) {
                  HapticFeedback.mediumImpact();
                  follow(details.localPosition.dx);
                },
                onLongPressMoveUpdate:
                    (details) => follow(details.localPosition.dx),
                onLongPressEnd: (_) => endDrag(),
                onLongPressCancel: endDrag,
                child: Row(
                  // Make the visual order explicit. The logical index remains
                  // stable while Arabic mirrors the destinations on screen.
                  textDirection: TextDirection.ltr,
                  children: [
                    for (var slot = 0; slot < n; slot++)
                      Builder(
                        builder: (context) {
                          final i = rtl ? n - 1 - slot : slot;
                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: i == widget.selectedIndex,
                              label: widget.items[i].label,
                              child: Center(
                                child: Icon(
                                  i == widget.selectedIndex
                                      ? widget.items[i].selectedIcon
                                      : widget.items[i].icon,
                                  size: i == widget.selectedIndex ? 27 : 25,
                                  color:
                                      i == widget.selectedIndex
                                          ? AppColors.goldLight
                                          : AppColors.text2,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
