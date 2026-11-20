import 'package:flutter/material.dart';

/// Shared tokens from the FindIt Figma UI kit.
class AppTheme {
  AppTheme._();
  static const brandColor = Color(0xFFFFA66B);
  static const brandSoft = Color(0xFFFFF2E8);
  static const brandAccent = brandColor;
  static const ink = Color(0xFF242424);
  static const muted = Color(0xFF737373);
  static const hint = Color(0xFFA3A3A3);
  static const border = Color(0xFFE8E8E8);
  static const surface = Color(0xFFF5F5F5);
  static final light = ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoSansKR',
    colorScheme: const ColorScheme.light(
      primary: brandColor,
      onPrimary: ink,
      secondary: brandSoft,
      onSecondary: ink,
      surface: Colors.white,
      onSurface: ink,
      outline: border,
      error: Color(0xFFD92D20),
    ),
    scaffoldBackgroundColor: Colors.white,
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: ink,
      elevation: 2,
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      contentTextStyle: const TextStyle(
        fontFamily: 'NotoSansKR',
        fontSize: 13,
        height: 1.5,
        fontWeight: FontWeight.w500,
        color: Colors.white,
      ),
      showCloseIcon: false,
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
    ),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      headlineSmall: TextStyle(
        fontSize: 22,
        height: 1.4,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      bodyLarge: TextStyle(fontSize: 14, height: 1.55, color: ink),
      bodyMedium: TextStyle(fontSize: 14, height: 1.55, color: ink),
      bodySmall: TextStyle(fontSize: 12, height: 1.5, color: muted),
      labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 24,
      toolbarHeight: 56,
      titleTextStyle: TextStyle(
        fontFamily: 'NotoSansKR',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: const TextStyle(fontSize: 14, color: hint),
      helperStyle: const TextStyle(fontSize: 12, color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: brandColor),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD92D20)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: brandColor,
        foregroundColor: ink,
        minimumSize: const Size(0, 52),
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: 'NotoSansKR',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: ink,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: border),
        textStyle: const TextStyle(
          fontFamily: 'NotoSansKR',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: ink),
    ),
    dividerTheme: const DividerThemeData(color: border, thickness: 1, space: 1),
    chipTheme: ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: brandSoft,
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected) ? brandColor : border,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      labelStyle: const TextStyle(
        fontFamily: 'NotoSansKR',
        fontSize: 12,
        color: muted,
      ),
      secondaryLabelStyle: const TextStyle(
        fontFamily: 'NotoSansKR',
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      showCheckmark: false,
    ),
  );
}
