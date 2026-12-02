import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/app_dimens.dart';

/// Rounded surface card with a hairline border; tappable when [onTap] is set.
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
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppDimens.radius);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            color: gradient == null ? colors.surface : null,
            gradient: gradient,
            borderRadius: radius,
            border: Border.all(color: colors.divider),
          ),
          child: child,
        ),
      ),
    );
  }
}
