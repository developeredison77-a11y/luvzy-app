import 'package:flutter/material.dart';

import '../style/app_colors.dart';
import '../style/text_styles.dart';
import 'glass/glass_icon_badge.dart';

/// Nothing to show yet: a glowing icon, a title, a message and an optional action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final action = this.action;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassIconBadge(icon: icon, size: 72),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Styles.quicksand16Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Styles.quicksand13.copyWith(color: colors.textMuted),
          ),
          if (action != null) ...[const SizedBox(height: 16), action],
        ],
      ),
    );
  }
}
