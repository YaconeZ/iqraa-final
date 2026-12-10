import 'package:flutter/material.dart';

/// Colores del Mushaf en modo día y modo noche.
class MushafColors {
  final Color bg, text, ornament, active, selected, chrome, onChrome;
  const MushafColors({
    required this.bg,
    required this.text,
    required this.ornament,
    required this.active,
    required this.selected,
    required this.chrome,
    required this.onChrome,
  });

  static const night = MushafColors(
    bg: Color(0xFF05070B),
    text: Color(0xFFEDE8DA),
    ornament: Color(0xFFBFDDF4),
    active: Color(0xFFBFE7FF),
    selected: Color(0xFFEDE8DA),
    chrome: Color(0xF00B1018),
    onChrome: Color(0xFFF2F7FC),
  );

  static const day = MushafColors(
    bg: Color(0xFFFBF6E8),
    text: Color(0xFF1A1A1A),
    ornament: Color(0xFF8A6D1F),
    active: Color(0xFF7F2633),
    selected: Color(0xFF1A1A1A),
    chrome: Color(0xF5FFFFFF),
    onChrome: Color(0xFF1A1A1A),
  );
}
