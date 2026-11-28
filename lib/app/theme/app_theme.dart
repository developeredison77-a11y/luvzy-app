import 'package:flutter/material.dart';

import '../../core/constants/app_tokens.dart';

/// The app theme, using the established English typography.
ThemeData buildAppTheme() {
  final scheme = const ColorScheme.dark(
    primary: AppTokens.violet,
    secondary: AppTokens.pink,
    surface: AppTokens.surface,
    error: AppTokens.danger,
    onPrimary: Colors.white,
    onSecondary: Colors.white,
    onSurface: AppTokens.text,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppTokens.background,
    textTheme: _textTheme(),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppTokens.background,
      foregroundColor: AppTokens.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppTokens.surface2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      hintStyle: const TextStyle(color: AppTokens.dim),
      labelStyle: const TextStyle(color: AppTokens.muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTokens.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTokens.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTokens.violet, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTokens.danger),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppTokens.surface,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radius),
        side: const BorderSide(color: AppTokens.line),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppTokens.surface3,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppTokens.background,
      indicatorColor: AppTokens.purple.withValues(alpha: .24),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? AppTokens.violet
              : AppTokens.dim,
        ),
      ),
    ),
  );
}

TextTheme _textTheme() {
  return const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.7,
    ),
    headlineMedium: TextStyle(
      fontSize: 25,
      height: 1.2,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    ),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: 15, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, height: 1.45),
  );
}
