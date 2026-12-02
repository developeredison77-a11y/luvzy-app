import 'package:flutter/material.dart';

/// Quicksand text presets. Every UI text uses Quicksand; the theme sets it
/// as the default family, and these presets fix size and weight. Colors
/// come from the theme unless given, so use `.copyWith(color: ...)` with
/// `AppColors.of(context)` or `Palette` when a text needs its own color.
abstract final class Styles {
  static const String quicksand = 'Quicksand';

  /// Any size/weight combination not covered by a preset.
  static TextStyle quicksandDynamic({
    double? size,
    FontWeight? weight,
    Color? color,
    double? height,
    double? letterSpacing,
    TextDecoration? decoration,
  }) => TextStyle(
    fontFamily: quicksand,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: height,
    letterSpacing: letterSpacing,
    decoration: decoration,
  );

  static const quicksand10 = TextStyle(
    fontFamily: quicksand,
    fontSize: 10,
    fontWeight: FontWeight.w400,
  );

  static const quicksand11 = TextStyle(
    fontFamily: quicksand,
    fontSize: 11,
    fontWeight: FontWeight.w400,
  );

  static const quicksand12 = TextStyle(
    fontFamily: quicksand,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );

  static const quicksand13 = TextStyle(
    fontFamily: quicksand,
    fontSize: 13,
    fontWeight: FontWeight.w400,
  );

  static const quicksand14 = TextStyle(
    fontFamily: quicksand,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  static const quicksand15 = TextStyle(
    fontFamily: quicksand,
    fontSize: 15,
    fontWeight: FontWeight.w400,
  );

  static const quicksand16 = TextStyle(
    fontFamily: quicksand,
    fontSize: 16,
    fontWeight: FontWeight.w400,
  );

  static const quicksand17 = TextStyle(
    fontFamily: quicksand,
    fontSize: 17,
    fontWeight: FontWeight.w400,
  );

  static const quicksand18 = TextStyle(
    fontFamily: quicksand,
    fontSize: 18,
    fontWeight: FontWeight.w400,
  );

  static const quicksand20 = TextStyle(
    fontFamily: quicksand,
    fontSize: 20,
    fontWeight: FontWeight.w400,
  );

  static const quicksand22 = TextStyle(
    fontFamily: quicksand,
    fontSize: 22,
    fontWeight: FontWeight.w400,
  );

  static const quicksand24 = TextStyle(
    fontFamily: quicksand,
    fontSize: 24,
    fontWeight: FontWeight.w400,
  );

  static const quicksand25 = TextStyle(
    fontFamily: quicksand,
    fontSize: 25,
    fontWeight: FontWeight.w400,
  );

  static const quicksand28 = TextStyle(
    fontFamily: quicksand,
    fontSize: 28,
    fontWeight: FontWeight.w400,
  );

  static const quicksand32 = TextStyle(
    fontFamily: quicksand,
    fontSize: 32,
    fontWeight: FontWeight.w400,
  );

  static const quicksand10Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 10,
    fontWeight: FontWeight.w500,
  );

  static const quicksand11Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 11,
    fontWeight: FontWeight.w500,
  );

  static const quicksand12Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );

  static const quicksand13Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 13,
    fontWeight: FontWeight.w500,
  );

  static const quicksand14Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );

  static const quicksand15Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 15,
    fontWeight: FontWeight.w500,
  );

  static const quicksand16Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 16,
    fontWeight: FontWeight.w500,
  );

  static const quicksand17Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 17,
    fontWeight: FontWeight.w500,
  );

  static const quicksand18Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 18,
    fontWeight: FontWeight.w500,
  );

  static const quicksand20Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 20,
    fontWeight: FontWeight.w500,
  );

  static const quicksand22Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 22,
    fontWeight: FontWeight.w500,
  );

  static const quicksand24Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 24,
    fontWeight: FontWeight.w500,
  );

  static const quicksand25Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 25,
    fontWeight: FontWeight.w500,
  );

  static const quicksand28Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 28,
    fontWeight: FontWeight.w500,
  );

  static const quicksand32Medium = TextStyle(
    fontFamily: quicksand,
    fontSize: 32,
    fontWeight: FontWeight.w500,
  );

  static const quicksand10SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 10,
    fontWeight: FontWeight.w600,
  );

  static const quicksand11SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 11,
    fontWeight: FontWeight.w600,
  );

  static const quicksand12SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  static const quicksand13SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );

  static const quicksand14SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  static const quicksand15SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );

  static const quicksand16SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );

  static const quicksand17SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );

  static const quicksand18SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  static const quicksand20SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 20,
    fontWeight: FontWeight.w600,
  );

  static const quicksand22SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 22,
    fontWeight: FontWeight.w600,
  );

  static const quicksand24SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 24,
    fontWeight: FontWeight.w600,
  );

  static const quicksand25SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 25,
    fontWeight: FontWeight.w600,
  );

  static const quicksand28SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 28,
    fontWeight: FontWeight.w600,
  );

  static const quicksand32SemiBold = TextStyle(
    fontFamily: quicksand,
    fontSize: 32,
    fontWeight: FontWeight.w600,
  );

  static const quicksand10Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 10,
    fontWeight: FontWeight.w700,
  );

  static const quicksand11Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 11,
    fontWeight: FontWeight.w700,
  );

  static const quicksand12Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );

  static const quicksand13Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 13,
    fontWeight: FontWeight.w700,
  );

  static const quicksand14Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 14,
    fontWeight: FontWeight.w700,
  );

  static const quicksand15Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 15,
    fontWeight: FontWeight.w700,
  );

  static const quicksand16Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 16,
    fontWeight: FontWeight.w700,
  );

  static const quicksand17Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 17,
    fontWeight: FontWeight.w700,
  );

  static const quicksand18Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  );

  static const quicksand20Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 20,
    fontWeight: FontWeight.w700,
  );

  static const quicksand22Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 22,
    fontWeight: FontWeight.w700,
  );

  static const quicksand24Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 24,
    fontWeight: FontWeight.w700,
  );

  static const quicksand25Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 25,
    fontWeight: FontWeight.w700,
  );

  static const quicksand28Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 28,
    fontWeight: FontWeight.w700,
  );

  static const quicksand32Bold = TextStyle(
    fontFamily: quicksand,
    fontSize: 32,
    fontWeight: FontWeight.w700,
  );
}
