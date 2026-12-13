import 'package:flutter/material.dart';

import '../../style/palette.dart';

/// An icon in a softly glowing translucent circle.
class GlassIconBadge extends StatelessWidget {
  const GlassIconBadge({
    required this.icon,
    this.color = Palette.violet,
    this.size = 40,
    super.key,
  });

  final IconData icon;
  final Color color;

  /// Diameter of the circle.
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color.withValues(alpha: .14),
      border: Border.all(color: color.withValues(alpha: .45)),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: .3),
          blurRadius: 14,
          spreadRadius: -4,
        ),
      ],
    ),
    child: SizedBox.square(
      dimension: size,
      child: Icon(icon, size: size * .5, color: color),
    ),
  );
}
