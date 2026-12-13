import 'package:flutter/material.dart';

import '../home_skeleton_style.dart';
import 'boy_home_skeletons.dart';
import 'boy_home_tokens.dart';

/// The boy's Home while the member's profile loads: the same sections, in
/// the same order and gaps as the loaded page, drawn as bones. It stands in
/// the page's children (the page keeps its scroll and padding), is announced
/// once as "Loading…", and cannot be tapped.
class BoyHomeSkeleton extends StatelessWidget {
  const BoyHomeSkeleton({required this.firstName, super.key});

  /// The first name for the greeting's bar (it sizes the bar like the text).
  final String firstName;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: BoyHomeTokens.section);
    const gapM = SizedBox(height: BoyHomeTokens.gapM);
    return HomeSkeletonStyle.page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BoyWelcomeSkeleton(firstName: firstName),
          gapM,
          const BoyActivitySkeleton(),
          gap,
          const BoyActiveSectionSkeleton(),
          gapM,
          const BoyRandomCardSkeleton(),
          gap,
          const BoyStoriesSkeleton(),
          gap,
          const BoySpotlightSkeleton(),
          gap,
          const BoyLikedSkeleton(),
        ],
      ),
    );
  }
}
