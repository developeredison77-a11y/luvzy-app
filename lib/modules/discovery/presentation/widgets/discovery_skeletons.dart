import 'package:flutter/material.dart';

import '../../../../core/text/text.dart';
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

/// A grid-card placeholder: a photo block with two text lines under it. It
/// fills the height it is given, so it fits a fixed-height sliver row and a
/// grid cell alike.
class MemberCardSkeleton extends StatelessWidget {
  const MemberCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final photo = box.hasBoundedHeight
          ? (box.maxHeight - 48).clamp(40.0, 600.0)
          : 160.0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LoadingSkeleton(height: photo, radius: 20),
          const SizedBox(height: 10),
          const FractionallySizedBox(
            widthFactor: .7,
            child: SkeletonLine(height: 13),
          ),
          const SizedBox(height: 7),
          const FractionallySizedBox(widthFactor: .45, child: SkeletonLine()),
        ],
      );
    },
  );
}

/// The Explore grid while the first page loads.
class MemberGridSkeleton extends StatelessWidget {
  const MemberGridSkeleton({this.rows = 2, super.key});

  final int rows;

  @override
  Widget build(BuildContext context) => _Announced(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth > 580 ? 3 : 2;
        return GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: columns * rows,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: .72,
          ),
          itemBuilder: (context, i) => const MemberCardSkeleton(),
        );
      },
    ),
  );
}

/// Likes / Matches rows: avatar, two lines and an action pill.
class MemberRowsSkeleton extends StatelessWidget {
  const MemberRowsSkeleton({this.count = 5, super.key});

  final int count;

  @override
  Widget build(BuildContext context) => _Announced(
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          const SkeletonListTile(avatar: 52, trailing: true),
      ],
    ),
  );
}

/// The Active members section: a heading line and a few member cards.
class ActiveMembersSkeleton extends StatelessWidget {
  const ActiveMembersSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _Announced(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SkeletonLine(width: 140, height: 16),
        const SizedBox(height: 8),
        for (var i = 0; i < 3; i++)
          const SkeletonListTile(avatar: 44, trailing: true),
      ],
    ),
  );
}

/// Discover: the swipe card and its round action buttons.
class DiscoverDeckSkeleton extends StatelessWidget {
  const DiscoverDeckSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _Announced(
    child: Column(
      children: [
        LoadingSkeleton(
          height: MediaQuery.sizeOf(context).height * .53,
          radius: 24,
        ),
        const SizedBox(height: 13),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SkeletonCircle(size: 54),
            SizedBox(width: 26),
            SkeletonCircle(size: 54),
            SizedBox(width: 26),
            SkeletonCircle(size: 54),
          ],
        ),
      ],
    ),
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
          aspectRatio: 1.18,
          child: LayoutBuilder(
            builder: (context, box) =>
                LoadingSkeleton(height: box.maxHeight, radius: 23),
          ),
        ),
        const SizedBox(height: 15),
        const SkeletonLine(width: 90, height: 11),
        const SizedBox(height: 10),
        const SkeletonLine(width: 180, height: 16),
        const SizedBox(height: 8),
        const SkeletonLine(width: 120, height: 14),
        const SizedBox(height: 16),
        const Row(
          children: [
            Expanded(child: LoadingSkeleton(height: 48, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: LoadingSkeleton(height: 48, radius: 16)),
            SizedBox(width: 10),
            Expanded(child: LoadingSkeleton(height: 48, radius: 16)),
          ],
        ),
        const SizedBox(height: 16),
        const LoadingSkeleton(height: 104, radius: 22),
        const SizedBox(height: 13),
        const Row(
          children: [
            LoadingSkeleton(height: 32, width: 76, radius: 16),
            SizedBox(width: 7),
            LoadingSkeleton(height: 32, width: 92, radius: 16),
            SizedBox(width: 7),
            LoadingSkeleton(height: 32, width: 64, radius: 16),
          ],
        ),
      ],
    ),
  );
}
