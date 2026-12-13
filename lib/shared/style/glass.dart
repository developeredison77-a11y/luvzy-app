import 'package:flutter/material.dart';

import 'palette.dart';

/// The "premium glass" look of LUVZY: dark translucent surfaces with a violet
/// outline, a faint top-left sheen and a soft violet glow. Every shared card,
/// pill, field, sheet, dialog and bar reads its values from here, so the whole
/// look can be tuned (or reverted) in one place.
///
/// Real blur (`BackdropFilter`) is expensive: use it only on a few fixed
/// surfaces (dialog scrim, bars over scrolling content). List cards get the
/// frosted look from [fill] alone.
abstract final class Glass {
  // Radii.

  /// Cards and panels.
  static const cardRadius = 22.0;

  /// Pills and chips (fully rounded).
  static const pillRadius = 999.0;

  /// Text fields.
  static const fieldRadius = 18.0;

  /// Corners of bottom sheets and dialogs.
  static const sheetRadius = 28.0;

  // Colors.

  /// Default violet outline (about 42% violet).
  static const border = Color(0x6BA855F7);

  /// Stronger outline for hero surfaces (the profile cards).
  static const borderStrong = Palette.tintBorder;

  /// Hairline violet (about 20%): dividers and bar edges.
  static const hairline = Color(0x33A855F7);

  /// Outline of text fields and other controls at rest (about 30% violet).
  static const fieldBorder = Color(0x4DA855F7);

  /// Thin white sheen on the top-left of a surface (about 5% white).
  static const highlight = Color(0x0DFFFFFF);

  /// Translucent dark fill of pills and chips.
  static const pillFill = Color(0x8C090B18);

  /// Field fill: a touch lighter than the page so inputs read as glass.
  static const fieldFill = Color(0x99141A30);

  /// Opaque-ish deep violet-navy behind dialogs and bottom sheets.
  static const sheetFill = Color(0xF2171331);

  /// Fill of fixed bars (header, bottom navigation).
  static const barFill = Color(0xE60D0F20);

  /// Glossy icon fill (bottom navigation): light lavender at the top fading to
  /// violet.
  static const iconGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFD8C8FF), Color(0xFF8B5CF6)],
  );

  /// The same for a selected icon: brighter, purple into pink.
  static const iconGradientSelected = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFE2C4FF), Palette.violet, Palette.pink],
    stops: [0, .55, 1],
  );

  /// Label of an unselected navigation item (light lavender).
  static const navLabel = Color(0xFFC4B5FD);

  /// Dark violet of a glyph drawn on top of a glossy icon (the play triangle).
  static const iconInk = Color(0xFF3B1D8F);

  /// Card fill: a faint sheen, then the dark page tone, then the violet tint
  /// at the bottom-right. The colors are the translucent glass tones
  /// pre-blended over [Palette.background], so the fill is opaque: a glow
  /// painted under a card never shows through it.
  static const fill = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0, .45, 1],
    colors: [Color(0xFF121525), Palette.background, Color(0xFF201443)],
  );

  /// Fill of hero cards (balances, plans): strong purple fading to the page
  /// tone. Opaque, like [fill] (purple at 50% over the background).
  static const heroFill = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF422383), Palette.background],
  );

  /// [gradient] with every color blended over [Palette.background] so it is
  /// opaque. Other gradient types pass through unchanged.
  static Gradient opaque(Gradient gradient) => gradient is LinearGradient
      ? LinearGradient(
          begin: gradient.begin,
          end: gradient.end,
          stops: gradient.stops,
          tileMode: gradient.tileMode,
          transform: gradient.transform,
          colors: [
            for (final c in gradient.colors)
              Color.alphaBlend(c, Palette.background),
          ],
        )
      : gradient;

  /// Violet glow under glass and gradient surfaces. Paint it on a
  /// `DecoratedBox` OUTSIDE the `Material`: a shadow on an `Ink` decoration is
  /// clipped to the Material's box.
  static List<BoxShadow> glow({double alpha = .3, double blur = 20}) => [
    BoxShadow(
      color: Palette.violet.withValues(alpha: alpha),
      blurRadius: blur,
      spreadRadius: -6,
      offset: const Offset(0, 8),
    ),
  ];

  /// Brand-gradient button glow (a little stronger).
  static List<BoxShadow> get buttonGlow => [
    BoxShadow(
      color: Palette.violet.withValues(alpha: .4),
      blurRadius: 18,
      spreadRadius: -4,
      offset: const Offset(0, 6),
    ),
  ];

  /// Gradient fill and violet border of a rounded glass surface.
  static BoxDecoration decoration({
    double radius = cardRadius,
    Gradient gradient = fill,
    Color borderColor = border,
  }) => BoxDecoration(
    gradient: opaque(gradient),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor),
  );
}
