import 'package:flutter/material.dart';

import 'luvzy_tabs.dart';
import 'page_skeleton.dart';

/// The pills of a scrolling [LuvzyTabs] (`expand: false`) as bones, for a
/// [PageSkeleton] that draws a page whose tab labels come from the server:
/// the same pills, spacing and padding, the one at [selectedIndex] in the
/// selected look, each painted as one solid bone. Not interactive.
class LuvzyTabsSkeleton extends StatelessWidget {
  const LuvzyTabsSkeleton({
    required this.labels,
    this.selectedIndex = 0,
    super.key,
  });

  final List<String> labels;
  final int selectedIndex;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    physics: const NeverScrollableScrollPhysics(),
    // As LuvzyTabs pads its scrolling row.
    padding: const EdgeInsetsDirectional.only(bottom: 12, end: 28),
    child: Row(
      children: [
        for (final (index, label) in labels.indexed) ...[
          if (index > 0) const SizedBox(width: 10),
          SkeletonBone(
            radius: 16,
            child: LuvzyTabPill(
              label: label,
              selected: index == selectedIndex,
              fit: false,
              onTap: () {},
            ),
          ),
        ],
      ],
    ),
  );
}
