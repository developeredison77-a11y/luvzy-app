import 'package:flutter/material.dart';

import 'glass/glass_card.dart';

/// Translucent glass card with a violet outline; tappable when [onTap] is set.
/// A non-null [gradient] replaces the default glass fill.
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.gradient,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: padding,
    gradient: gradient,
    onTap: onTap,
    child: child,
  );
}
