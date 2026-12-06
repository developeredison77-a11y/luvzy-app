import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/skeletons.dart';

/// Placeholder for a legal document: [sections] blocks of a title line and
/// a few paragraph lines.
class LegalSkeleton extends StatelessWidget {
  const LegalSkeleton({this.sections = 3, super.key});

  final int sections;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < sections; i++) ...[
              if (i > 0) const SizedBox(height: 24),
              const SkeletonLine(width: 180, height: 18),
              const SizedBox(height: 12),
              const SkeletonLine(),
              const SizedBox(height: 8),
              const SkeletonLine(),
              const SizedBox(height: 8),
              const SkeletonLine(),
              const SizedBox(height: 8),
              const FractionallySizedBox(
                widthFactor: .6,
                child: SkeletonLine(),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
