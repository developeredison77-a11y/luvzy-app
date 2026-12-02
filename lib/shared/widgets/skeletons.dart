import 'package:flutter/material.dart';

import '../../core/text/text.dart';
import '../style/app_colors.dart';

/// A placeholder block while content loads.
class LoadingSkeleton extends StatelessWidget {
  const LoadingSkeleton({
    required this.height,
    this.width,
    this.radius = 10,
    super.key,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.of(context).surfaceHigh,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// [count] stacked card placeholders, announced as "Loading…".
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    this.count = 3,
    this.itemHeight = 150,
    this.radius = 22,
    super.key,
  });

  final int count;
  final double itemHeight;
  final double radius;

  @override
  Widget build(BuildContext context) => Semantics(
    label: appText.commonLoading,
    child: Column(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          LoadingSkeleton(height: itemHeight, radius: radius),
        ],
      ],
    ),
  );
}
