import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_dimens.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// Placeholder shaped like the ratings page: the totals card and a few
/// rating rows.
class RatingsSkeleton extends StatelessWidget {
  const RatingsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: appText.commonLoading,
    child: const ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LoadingSkeleton(height: 150, radius: AppDimens.radius),
            SizedBox(height: 16),
            SkeletonLine(width: 130, height: 16),
            SizedBox(height: 10),
            _Rows(count: 3),
          ],
        ),
      ),
    ),
  );
}

/// Placeholder rating cards under the list while the next page loads.
class RatingsRowsSkeleton extends StatelessWidget {
  const RatingsRowsSkeleton({super.key});

  @override
  Widget build(BuildContext context) =>
      const SkeletonShimmer(child: _Rows(count: 2));
}

class _Rows extends StatelessWidget {
  const _Rows({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < count; i++)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: LoadingSkeleton(height: 84, radius: AppDimens.radius),
        ),
    ],
  );
}
