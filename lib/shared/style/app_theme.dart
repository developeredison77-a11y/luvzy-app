import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_dimens.dart';
import 'glass.dart';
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
        focusedErrorBorder: border(Palette.danger, 1.5),
      ),
      cardTheme: CardThemeData(
        color: Glass.fieldFill,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Glass.cardRadius),
          side: const BorderSide(color: Glass.border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Glass.pillFill,
        selectedColor: Palette.tint,
        disabledColor: Glass.pillFill,
        surfaceTintColor: Colors.transparent,
        side: const BorderSide(color: Glass.border),
        shape: const StadiumBorder(),
        checkmarkColor: Palette.white,
        labelStyle: Styles.quicksand13SemiBold.copyWith(
          color: colors.textPrimary,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Glass.sheetFill,
        surfaceTintColor: Colors.transparent,
        shadowColor: Palette.violet,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Glass.sheetRadius),
          side: const BorderSide(color: Glass.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: Glass.sheetFill,
        modalBackgroundColor: Glass.sheetFill,
        surfaceTintColor: Colors.transparent,
        shadowColor: Palette.violet,
        clipBehavior: Clip.antiAlias,
        dragHandleColor: Palette.violet.withValues(alpha: .6),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(Glass.sheetRadius),
          ),
          side: BorderSide(color: Glass.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Glass.sheetFill,
        surfaceTintColor: Colors.transparent,
        shadowColor: Palette.violet,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Glass.fieldRadius),
          side: const BorderSide(color: Glass.border),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: Palette.eyebrow,
        selectedColor: Palette.violet,
        selectedTileColor: Palette.tint,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return Palette.white.withValues(alpha: .38);
          }
          return states.contains(WidgetState.selected) ? Palette.white : null;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          final on = states.contains(WidgetState.selected);
          if (states.contains(WidgetState.disabled)) {
            return on ? Palette.purple.withValues(alpha: .35) : Glass.pillFill;
          }
          return on ? Palette.purple : Glass.pillFill;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Glass.hairline;
          return states.contains(WidgetState.selected)
              ? Palette.violet
              : Glass.border;
        }),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (!states.contains(WidgetState.selected)) return null;
          return states.contains(WidgetState.disabled)
              ? Palette.purple.withValues(alpha: .35)
              : Palette.purple;
        }),
        checkColor: const WidgetStatePropertyAll(Palette.white),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? Glass.hairline
                : Glass.borderStrong,
            width: 1.5,
          ),
        ),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Glass.hairline;
          return states.contains(WidgetState.selected)
              ? Palette.violet
              : Glass.borderStrong;
        }),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Palette.eyebrow,
          shape: const StadiumBorder(),
          textStyle: Styles.quicksand14Bold,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          backgroundColor: Glass.pillFill,
          side: const BorderSide(color: Glass.borderStrong),
          shape: const StadiumBorder(),
          textStyle: Styles.quicksand14Bold,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: Palette.purple,
          foregroundColor: Palette.white,
          shadowColor: Palette.violet,
          elevation: 6,
          shape: const StadiumBorder(),
          textStyle: Styles.quicksand14Bold,
        ),
      ),
      dividerTheme: const DividerThemeData(color: Glass.hairline, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: Palette.violet,
        linearTrackColor: Palette.violet.withValues(alpha: .18),
        circularTrackColor: Colors.transparent,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: Glass.sheetFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Glass.border),
        ),
        textStyle: Styles.quicksand12Medium.copyWith(color: colors.textPrimary),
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
