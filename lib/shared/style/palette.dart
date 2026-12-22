import 'package:flutter/material.dart';

/// LUVZY brand colors (from the approved dark prototype).
abstract final class Palette {
  static const background = Color(0xFF090B18);
  static const backgroundGlow = Color(0xFF100D20);
  static const surface = Color(0xFF141A30);
  static const surface2 = Color(0xFF1A2140);
  static const surface3 = Color(0xFF22274A);
  static const line = Color(0x26C4A9FF);
  static const text = Color(0xFFF8FAFC);
  static const muted = Color(0xFFA9B4CE);
  static const dim = Color(0xFF78839F);
  static const purple = Color(0xFF7C3AED);
  static const violet = Color(0xFFA855F7);

  /// Soft violet of the app-opening dot loader.
  static const lilac = Color(0xFFA78BFA);
  static const pink = Color(0xFFEA68C9);
  static const good = Color(0xFF22C55E);
  static const danger = Color(0xFFF36D8E);
  static const gold = Color(0xFFFACC15);

  /// Read-receipt ticks (two blue ticks, as in WhatsApp).
  static const tickRead = Color(0xFF53BDEB);
  static const eyebrow = Color(0xFFC2A0FF);
  static const white = Color(0xFFFFFFFF);
  static const black = Color(0xFF000000);

  /// Purple-tinted fill of active filter chips and the "Online now" glow.
  static const tint = Color(0x337C3AED);

  /// Violet outline of active filter chips.
  static const tintBorder = Color(0x80A855F7);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [purple, violet, pink],
  );

  static const glow = RadialGradient(
    center: Alignment.topRight,
    radius: 1.4,
    colors: [Color(0x337C3AED), Color(0x00090B18)],
  );
}
