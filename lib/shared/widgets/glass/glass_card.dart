import 'package:flutter/material.dart';

import '../../style/glass.dart';

/// A rounded translucent card: glass fill, violet outline, optional glow.
/// Tappable (ripple clipped to the shape) when [onTap] is set. It always
/// provides a `Material`, so ink-based children (list tiles, switches) work
/// inside it.
class GlassCard extends StatelessWidget {
  const GlassCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = Glass.cardRadius,
    this.gradient,
    this.borderColor = Glass.border,
    this.glow = false,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  /// Replaces the default [Glass.fill].
  final Gradient? gradient;
  final Color borderColor;

  /// Adds the soft violet glow outside the card.
  final bool glow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    final card = Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: shape,
        child: Ink(
          padding: padding,
          decoration: Glass.decoration(
            radius: radius,
            gradient: gradient ?? Glass.fill,
            borderColor: borderColor,
          ),
          child: child,
        ),
      ),
    );
    if (!glow) return card;
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: shape, boxShadow: Glass.glow()),
      child: card,
    );
  }
}
