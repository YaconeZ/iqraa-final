import 'package:flutter/material.dart';

/// Relleno para el contenido de una pantalla del shell.
///
/// El shell dibuja el cuerpo a pantalla completa (detrás de la barra superior y de
/// la barra de navegación), así que el contenido debe apartarse de ellas. Se usan
/// los márgenes reales que calcula el Scaffold (estado + barra superior, y barra
/// de navegación + gesto del sistema), no cifras fijas: funciona en cualquier móvil.
EdgeInsets pagePadding(
  BuildContext context, {
  double horizontal = 16,
  double top = 12,
  double bottom = 24,
}) {
  final p = MediaQuery.paddingOf(context);
  return EdgeInsets.fromLTRB(horizontal, p.top + top, horizontal, p.bottom + bottom);
}

/// Centra contenido (cargando, errores, avisos) dentro del área realmente libre.
class PageInsets extends StatelessWidget {
  final Widget child;
  const PageInsets({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.only(top: p.top, bottom: p.bottom),
      child: child,
    );
  }
}
