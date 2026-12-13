import 'package:flutter/material.dart';

import '../../../../core/text/text.dart';
import '../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../shared/widgets/skeletons.dart';

/// Announces a skeleton group as "Loading…" and hides its blocks from
/// screen readers.
class _Announced extends StatelessWidget {
  const _Announced({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: ExcludeSemantics(child: SkeletonShimmer(child: child)),
  );
}

const _twoDetails = [
  ProfileCardDetail('X', maxLines: 1),
  ProfileCardDetail('X'),
];

/// Likes / Matches while loading: two columns of profile cards with a tag
/// and a detail line.
class MemberRowsSkeleton extends StatelessWidget {
  const MemberRowsSkeleton({this.count = 6, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => ProfileCardGridSkeleton(
    columns: 2,
    rows: (count / 2).ceil(),
    details: _twoDetails,
  );
}

/// Member profile: hero photo, name lines, action buttons and bio lines.
class MemberProfileSkeleton extends StatelessWidget {
  const MemberProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _Announced(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.45,
          child: LayoutBuilder(
            builder: (context, box) =>
                LoadingSkeleton(height: box.maxHeight, radius: 22),
          ),
        ),
        const SizedBox(height: 16),
        const SkeletonLine(width: 150, height: 16),
        const SizedBox(height: 10),
        const SkeletonLine(width: 180, height: 14),
        const SizedBox(height: 8),
        const SkeletonLine(width: 120, height: 14),
        const SizedBox(height: 16),
        const LoadingSkeleton(height: 76, radius: 22),
        const SizedBox(height: 16),
        const Row(
          children: [
            LoadingSkeleton(height: 40, width: 84, radius: 20),
            SizedBox(width: 10),
            LoadingSkeleton(height: 40, width: 72, radius: 20),
            SizedBox(width: 10),
            LoadingSkeleton(height: 40, width: 80, radius: 20),
          ],
        ),
        const SizedBox(height: 20),
        const Row(
          children: [
            Expanded(child: LoadingSkeleton(height: 52, radius: 26)),
            SizedBox(width: 12),
            Expanded(child: LoadingSkeleton(height: 52, radius: 26)),
          ],
        ),
        const SizedBox(height: 12),
        const Row(
          children: [
            Expanded(child: LoadingSkeleton(height: 52, radius: 26)),
            SizedBox(width: 12),
            Expanded(child: LoadingSkeleton(height: 52, radius: 26)),
          ],
        ),
      ],
    ),
  );
}
