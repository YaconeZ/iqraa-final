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
    active: Color(0x55BFDDF4),
    selected: Color(0x33FFFFFF),
    chrome: Color(0xF00B1018),
    onChrome: Color(0xFFF2F7FC),
  );

  static const day = MushafColors(
    bg: Color(0xFFFBF6E8),
    text: Color(0xFF1A1A1A),
    ornament: Color(0xFF8A6D1F),
    active: Color(0x66D9B44A),
    selected: Color(0x26000000),
    chrome: Color(0xF5FFFFFF),
    onChrome: Color(0xFF1A1A1A),
  );
}
