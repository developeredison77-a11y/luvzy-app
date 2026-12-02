import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';

/// A section title with its subtitle and an optional small label on the end
/// side (for example how many members are online).
class SectionIntro extends StatelessWidget {
  const SectionIntro({
    required this.title,
    required this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String subtitle;
  final String? action;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final action = this.action;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: Styles.quicksand18Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ),
              Text(
                subtitle,
                style: Styles.quicksand11.copyWith(color: colors.textMuted),
              ),
            ],
          ),
        ),
        if (action != null)
          Text(
            action,
            style: Styles.quicksandDynamic(
              size: 10,
              weight: FontWeight.w800,
              color: Palette.violet,
              letterSpacing: .9,
            ),
          ),
      ],
    );
  }
}
