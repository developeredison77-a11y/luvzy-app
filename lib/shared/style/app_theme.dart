import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_dimens.dart';
import 'palette.dart';
import 'text_styles.dart';

/// LUVZY's approved dark theme, Quicksand throughout.
abstract final class AppTheme {
  static ThemeData get dark {
    const colors = AppColors.dark;
    const scheme = ColorScheme.dark(
      primary: Palette.violet,
      secondary: Palette.pink,
      surface: Palette.surface,
      error: Palette.danger,
      onPrimary: Palette.white,
      onSecondary: Palette.white,
      onSurface: Palette.text,
    );
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimens.fieldRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: Styles.quicksand,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.background,
      extensions: const [colors],
      textTheme: _textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: Styles.quicksand18Bold.copyWith(
          color: colors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.fieldFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        hintStyle: TextStyle(color: colors.textDim),
        labelStyle: TextStyle(color: colors.textMuted),
        border: border(colors.fieldBorder),
        enabledBorder: border(colors.fieldBorder),
        focusedBorder: border(Palette.violet, 1.5),
        errorBorder: border(Palette.danger),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimens.radius),
          side: BorderSide(color: colors.divider),
        ),
      ),
      dialogTheme: DialogThemeData(backgroundColor: colors.surfaceRaised),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceRaised,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.background,
        indicatorColor: Palette.purple.withValues(alpha: .24),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => Styles.quicksandDynamic(
            size: 10,
            weight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? Palette.violet
                : colors.textDim,
          ),
        ),
      ),
    );
  }

  static const _textTheme = TextTheme(
    headlineLarge: TextStyle(
      fontSize: 32,
      height: 1.12,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.7,
    ),
    headlineMedium: TextStyle(
      fontSize: 25,
      height: 1.2,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
    ),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: 15, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, height: 1.5),
    bodySmall: TextStyle(fontSize: 12, height: 1.45),
  );
}
