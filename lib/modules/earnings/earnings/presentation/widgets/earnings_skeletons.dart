import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// Placeholder shaped like the earnings page: balance card, three metric
/// cards, the chart and a few activity rows.
class EarningsSkeleton extends StatelessWidget {
  const EarningsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const LoadingSkeleton(height: 170, radius: 22),
            const SizedBox(height: 16),
            const SkeletonLine(width: 130, height: 16),
            const SizedBox(height: 10),
            const Row(
              children: [
                Expanded(child: LoadingSkeleton(height: 84, radius: 18)),
                SizedBox(width: 10),
                Expanded(child: LoadingSkeleton(height: 84, radius: 18)),
                SizedBox(width: 10),
                Expanded(child: LoadingSkeleton(height: 84, radius: 18)),
              ],
            ),
            const SizedBox(height: 16),
            const LoadingSkeleton(height: 180, radius: 22),
            const SizedBox(height: 16),
            const SkeletonLine(width: 110, height: 16),
            for (var i = 0; i < 3; i++) ...[
              if (i > 0)
                Divider(height: 1, color: AppColors.of(context).divider),
              const SkeletonListTile(avatar: 40),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Placeholder for the withdraw and payout account forms: summary line,
/// fields and the submit button.
class EarningsFormSkeleton extends StatelessWidget {
  const EarningsFormSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: appText.commonLoading,
    child: const ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SkeletonLine(width: 200, height: 14),
            SizedBox(height: 16),
            LoadingSkeleton(height: 56, radius: 14),
            SizedBox(height: 12),
            LoadingSkeleton(height: 56, radius: 14),
            SizedBox(height: 16),
            LoadingSkeleton(height: 50, radius: 25),
          ],
        ),
      ),
    ),
  );
}

/// Placeholder rows shaped like [EarningsTransactionTile] and
/// [WithdrawalTile] cards (one 66px card per row, 8px apart): the footer
/// while the next page loads, and a tab's first page. The caller says
/// "Loading..." to screen readers.
class EarningsRowsSkeleton extends StatelessWidget {
  const EarningsRowsSkeleton({this.count = 2, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < count; i++)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: LoadingSkeleton(height: 66, radius: AppDimens.radius),
          ),
      ],
    ),
  );
}
