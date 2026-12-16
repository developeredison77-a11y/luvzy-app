import 'package:flutter/material.dart';

import '../page_skeleton.dart';
import 'profile_card_grid.dart';

/// [rows] x [columns] card placeholders sharing one shimmer, announced as
/// [label] ("Loading…" by default).
///
/// [itemBuilder] draws the page's REAL cards (the same widget, with the same
/// actions and details lines, built from placeholder members) as bones in the
/// same grid the loaded list uses: the skeleton then has the layout of the
/// content by construction. Cards built there must have no key (no entrance
/// animation) and make no request (no photo URL).
class ProfileCardGridSkeleton extends StatelessWidget {
  const ProfileCardGridSkeleton({
    required this.columns,
    required this.itemBuilder,
    this.rows = 2,
    this.spacing = 12,
    this.label,
    this.boneColor,
    super.key,
  });

  final int columns;

  /// Builds the real card at an index (see the class doc).
  final ProfileCardBuilder itemBuilder;

  /// Overrides the bone color of the group (see [PageSkeleton.boneColor]).
  final Color? boneColor;

  /// What screen readers announce; defaults to "Loading…".
  final String? label;
  final int rows;
  final double spacing;

  @override
  Widget build(BuildContext context) => PageSkeleton(
    label: label,
    boneColor: boneColor,
    child: ProfileCardGrid(
      columns: columns,
      count: rows * columns,
      spacing: spacing,
      builder: itemBuilder,
    ),
  );
}
