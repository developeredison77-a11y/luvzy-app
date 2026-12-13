import 'package:flutter/material.dart';

import 'home_skeleton_style.dart';
import 'home_skeletons.dart';

/// A girl's Home while her profile loads: the same sections, in the same
/// order and gaps as the loaded page, drawn as bones. It stands in the page's
/// children (the page keeps its scroll and padding), is announced once as
/// "Loading…", and cannot be tapped.
class GirlHomeSkeleton extends StatelessWidget {
  const GirlHomeSkeleton({required this.firstName, super.key});

  /// The first name for the greeting's bar (it sizes the bar like the text).
  final String firstName;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 24);
    return HomeSkeletonStyle.page(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GirlHeroSkeleton(firstName: firstName),
          gap,
          const GirlActiveSectionSkeleton(),
          gap,
          const HomeStoriesSkeleton(),
          gap,
          const HomeSpotlightSkeleton(canBook: false),
          gap,
          const GirlLikedSkeleton(),
        ],
      ),
    );
  }
}
