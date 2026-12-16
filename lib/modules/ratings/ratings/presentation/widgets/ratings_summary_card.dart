import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/rating_stars.dart';
import '../../../domain/entities/host_rating.dart';

/// The host's totals as the server counts them: the average with its stars
/// and the number of ratings, and a bar for each star count.
class RatingsSummaryCard extends StatelessWidget {
  const RatingsSummaryCard({required this.summary, super.key});

  final RatingsSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final average = summary.average;
    final largest = summary.distribution.values.fold<int>(
      0,
      (a, b) => a > b ? a : b,
    );
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Semantics(
            container: true,
            label: average == null
                ? l10n.ratingsNoAverage
                : '${l10n.ratingsAverageLabel(average.toStringAsFixed(1))}, '
                      '${l10n.ratingsTotal(summary.total)}',
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  average == null ? '—' : average.toStringAsFixed(1),
                  key: const ValueKey('ratings-average'),
                  style: Styles.quicksand32Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                RatingStars(value: average ?? 0, size: 18),
                const SizedBox(height: 6),
                Text(
                  average == null
                      ? l10n.ratingsNoAverage
                      : l10n.ratingsTotal(summary.total),
                  key: const ValueKey('ratings-total'),
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              children: [
                for (var stars = ratingStarCount; stars >= 1; stars--)
                  _DistributionRow(
                    stars: stars,
                    count: summary.distribution[stars] ?? 0,
                    largest: largest,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DistributionRow extends StatelessWidget {
  const _DistributionRow({
    required this.stars,
    required this.count,
    required this.largest,
  });

  final int stars;
  final int count;
  final int largest;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final fraction = largest == 0 ? 0.0 : count / largest;
    return Semantics(
      label: appText.ratingsDistributionRow(stars, count),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            SizedBox(
              width: 12,
              child: Text(
                '$stars',
                style: Styles.quicksand12Bold.copyWith(color: colors.textMuted),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: SkeletonBone(
                radius: 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(
                    children: [
                      Container(height: 8, color: colors.surfaceHigh),
                      FractionallySizedBox(
                        widthFactor: fraction,
                        child: Container(
                          key: ValueKey('ratings-bar-$stars'),
                          height: 8,
                          color: Palette.gold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 26,
              child: Text(
                '$count',
                textAlign: TextAlign.end,
                style: Styles.quicksand12.copyWith(color: colors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
