import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';
import '../style/palette.dart';
import '../style/text_styles.dart';
import 'gradient_button.dart';
import 'glass/glass_card.dart';
import 'glass/glass_icon_badge.dart';

/// A glass card with a glowing icon, a title and a message.
class StateNote extends StatelessWidget {
  const StateNote({
    required this.icon,
    required this.title,
    required this.message,
    this.color = Palette.violet,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GlassIconBadge(icon: icon, color: color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Styles.quicksand14Bold),
              const SizedBox(height: 4),
              Text(
                message,
                style: Styles.quicksand12.copyWith(
                  color: AppColors.of(context).textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A failed load: what went wrong and a Retry button.
class ErrorNote extends StatelessWidget {
  const ErrorNote({
    required this.title,
    required this.message,
    this.onRetry,
    super.key,
  });

  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final retry = onRetry;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: StateNote(
            icon: Icons.wifi_off_rounded,
            title: title,
            message: message,
            color: Palette.gold,
          ),
        ),
        if (retry != null) ...[
          const SizedBox(height: 8),
          AppOutlineButton(
            label: appText.commonActionRetry,
            icon: Icons.refresh_rounded,
            onPressed: retry,
          ),
        ],
      ],
    );
  }
}
