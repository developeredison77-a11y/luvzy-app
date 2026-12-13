import 'package:flutter/material.dart';

import '../../../../../../shared/style/glass.dart';
import '../../../../../../shared/style/palette.dart';

/// Colors, radii and spacing of the boy's Home page. They are page-specific:
/// the shared [Palette] and `AppColors` stay as they are.
abstract final class BoyHomeTokens {
  static const accent = Color(0xFFA66BFF);
  static const pink = Color(0xFFEC5BC4);
  static const text = Color(0xFFF5F5FA);
  static const muted = Color(0xFFB4B6C7);
  static const dim = Color(0xFF8D90A6);
  static const online = Color(0xFF22C55E);
  static const coin = Color(0xFFFACC15);
  static const eyebrow = Palette.eyebrow;

  /// Hairline violet of dividers and skeleton lines.
  static const border = Glass.hairline;

  /// Stronger outline of the round action buttons (white at 22%).
  static const outline = Color(0x38FFFFFF);

  static const radius = Glass.cardRadius;
  static const radiusSmall = 14.0;

  /// The 8-point steps between and inside sections.
  static const gap = 8.0;
  static const gapM = 16.0;
  static const section = 24.0;

  /// Smallest comfortable tap target.
  static const tap = 48.0;

  /// A glass card; the tinted variant (Spotlight cards) has a stronger
  /// outline. [glow] adds the soft violet glow: use it only where the
  /// decoration is not painted by an `Ink` inside a `Material`, which would
  /// clip the shadow.
  static BoxDecoration cardDecoration({
    bool tinted = false,
    bool glow = false,
  }) => Glass.decoration(
    radius: radius,
    borderColor: tinted ? Glass.borderStrong : Glass.border,
  ).copyWith(boxShadow: glow ? Glass.glow() : null);
}
