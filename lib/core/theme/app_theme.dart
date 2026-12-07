import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF05070B);
  static const bg2 = Color(0xFF0B1018);
  static const card = Color(0xFF111923);
  static const gold = Color(0xFFBFDDF4);
  static const goldLight = Color(0xFFF1F8FF);
  static const text = Color(0xFFF2F7FC);
  static const text2 = Color(0xFFA9B9C9);
  static const divider = Color(0xFF2A3A4A);
}

ThemeData buildTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.gold,
    onPrimary: AppColors.bg,
    secondary: AppColors.goldLight,
    surface: AppColors.card,
    onSurface: AppColors.text,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent, foregroundColor: AppColors.text, elevation: 0, scrolledUnderElevation: 0),
    dividerColor: AppColors.divider,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.bg2,
      indicatorColor: AppColors.gold.withOpacity(0.2),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? AppColors.gold : AppColors.text2)),
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
          fontSize: 12,
          color: s.contains(WidgetState.selected) ? AppColors.gold : AppColors.text2)),
    ),
    textTheme: const TextTheme().apply(bodyColor: AppColors.text, displayColor: AppColors.text),
  );
}
