import 'package:flutter/material.dart';

import 'glass.dart';
import 'palette.dart';

/// Text and surface colors that depend on the theme. Read them with
/// `AppColors.of(context)` instead of checking brightness per widget.
/// LUVZY ships the dark theme only.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.textPrimary,
    required this.textMuted,
    required this.textDim,
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceHigh,
    required this.fieldFill,
    required this.fieldBorder,
    required this.divider,
  });

  /// Headings, input text and other high-emphasis text.
  final Color textPrimary;

  /// Supporting copy.
  final Color textMuted;

  /// Hints, captions and disabled labels.
  final Color textDim;

  /// Page background.
  final Color background;

  /// Cards.
  final Color surface;

  /// Sheets, dialogs and nested panels.
  final Color surfaceRaised;

  /// Avatars, skeletons and toasts.
  final Color surfaceHigh;
  final Color fieldFill;
  final Color fieldBorder;
  final Color divider;

  static const dark = AppColors(
    textPrimary: Palette.text,
    textMuted: Palette.muted,
    textDim: Palette.dim,
    background: Palette.background,
    surface: Palette.surface,
    surfaceRaised: Palette.surface2,
    surfaceHigh: Palette.surface3,
    fieldFill: Glass.fieldFill,
    fieldBorder: Glass.fieldBorder,
    divider: Glass.hairline,
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? dark;

  // Required by ThemeExtension (framework override).
  @override
  AppColors copyWith({
    Color? textPrimary,
    Color? textMuted,
    Color? textDim,
    Color? background,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceHigh,
    Color? fieldFill,
    Color? fieldBorder,
    Color? divider,
  }) => AppColors(
    textPrimary: textPrimary ?? this.textPrimary,
    textMuted: textMuted ?? this.textMuted,
    textDim: textDim ?? this.textDim,
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceRaised: surfaceRaised ?? this.surfaceRaised,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    fieldFill: fieldFill ?? this.fieldFill,
    fieldBorder: fieldBorder ?? this.fieldBorder,
    divider: divider ?? this.divider,
  );

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t) ?? a;
    return AppColors(
      textPrimary: mix(textPrimary, other.textPrimary),
      textMuted: mix(textMuted, other.textMuted),
      textDim: mix(textDim, other.textDim),
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      fieldFill: mix(fieldFill, other.fieldFill),
      fieldBorder: mix(fieldBorder, other.fieldBorder),
      divider: mix(divider, other.divider),
    );
  }
}
