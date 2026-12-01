import 'package:flutter/material.dart';

/// Palette reprise de l'application Admin (web) pour que les deux interfaces
/// de « Cantine » partagent la même identité visuelle.
class AppColors {
  AppColors._();

  // Ember — l'accent chaleureux de la cantine.
  static const ember50 = Color(0xFFFDF4EE);
  static const ember100 = Color(0xFFFBE6D7);
  static const ember200 = Color(0xFFF6C9AC);
  static const ember400 = Color(0xFFE67F4C);
  static const ember500 = Color(0xFFD9612E);
  static const ember600 = Color(0xFFBB4A20);
  static const ember700 = Color(0xFF983A1C);

  // Leaf — le vert d'accompagnement (succès / disponible / actif).
  static const leaf50 = Color(0xFFF2F8EE);
  static const leaf100 = Color(0xFFE1F0D7);
  static const leaf200 = Color(0xFFC3E0B1);
  static const leaf500 = Color(0xFF59963F);
  static const leaf600 = Color(0xFF457831);
  static const leaf700 = Color(0xFF385F29);

  // Ink — les neutres chauds qui forment la base de l'interface.
  static const ink50 = Color(0xFFF9F7F5);
  static const ink100 = Color(0xFFF1EDE8);
  static const ink200 = Color(0xFFE2DBD3);
  static const ink300 = Color(0xFFCBBFB2);
  static const ink400 = Color(0xFFA89A89);
  static const ink500 = Color(0xFF8A7A68);
  static const ink600 = Color(0xFF6F5F4F);
  static const ink700 = Color(0xFF584B3E);
  static const ink800 = Color(0xFF362D24);
  static const ink900 = Color(0xFF241E18);

  static const danger = Color(0xFFC0392B);
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.ember500,
    primary: AppColors.ember500,
    onPrimary: Colors.white,
    secondary: AppColors.leaf600,
    surface: Colors.white,
    error: AppColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.ink50,
    fontFamily: 'Roboto',
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.ink50,
      foregroundColor: AppColors.ink900,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.ink900,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.ink200),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.ink200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.ink200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.ember500, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.ember500,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink800,
        side: const BorderSide(color: AppColors.ink300),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.ember600),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.ink100,
      labelStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: Colors.white,
      selectedItemColor: AppColors.ember600,
      unselectedItemColor: AppColors.ink400,
      showUnselectedLabels: true,
      type: BottomNavigationBarType.fixed,
    ),
    dividerTheme: const DividerThemeData(color: AppColors.ink200, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.ink900,
      contentTextStyle: const TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
