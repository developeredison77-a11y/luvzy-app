import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../host_plans/plans/presentation/format/plan_formats.dart';
import '../../../domain/entities/home_promo.dart';

/// The paid girl's Home promo: her current plan's name and what it pays per
/// unit, exactly as the server sends it (paise, formatted only), with a note
/// that these are rates and not a forecast. Static; tapping opens the host
/// plans page.
class HomePlanRatesCard extends StatelessWidget {
  const HomePlanRatesCard({
    required this.promo,
    required this.onOpenPlans,
    super.key,
  });

  final HomePlanRatesPromo promo;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final earnings = promo.earnings;
    final locale = text.localeName;
    return Semantics(
      container: true,
      button: true,
      child: InkWell(
        key: const ValueKey('home-promo-rates'),
        onTap: onOpenPlans,
        borderRadius: BorderRadius.circular(Glass.cardRadius),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            gradient: Glass.fill,
            borderRadius: BorderRadius.circular(Glass.cardRadius),
            border: Border.all(color: Glass.border),
            boxShadow: Glass.glow(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    size: 18,
                    color: Palette.gold,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        text.homePromoRatesTitle(promo.planName),
                        style: Styles.quicksand16Bold.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _Rate(
                label: text.homePromoRateVideo,
                value: text.hostPlansRateYouEarnPerMin(
                  formatPaise(locale, earnings.videoMinute),
                ),
              ),
              _Rate(
                label: text.homePromoRateAudio,
                value: text.hostPlansRateYouEarnPerMin(
                  formatPaise(locale, earnings.audioMinute),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text.homePromoRateChat(
                  formatPaise(locale, earnings.chatPackage),
                  formatCount(locale, promo.chatMessageLimit),
                ),
                style: Styles.quicksand14.copyWith(color: colors.textPrimary),
              ),
              const SizedBox(height: 8),
              Text(
                text.homePromoRatesNote,
                style: Styles.quicksand11.copyWith(color: colors.textDim),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Flexible(
                    child: Text(
                      text.homePromoRatesAction,
                      style: Styles.quicksand14Bold.copyWith(
                        color: Palette.eyebrow,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: Palette.eyebrow,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rate extends StatelessWidget {
  const _Rate({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: Styles.quicksand14.copyWith(color: colors.textMuted),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Styles.quicksand14Bold.copyWith(color: colors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
