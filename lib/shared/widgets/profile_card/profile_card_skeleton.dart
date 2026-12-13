import 'package:flutter/material.dart';

import '../../../core/text/text.dart';
import '../../style/glass.dart';
import '../../style/text_styles.dart';
import '../skeletons.dart';
import 'profile_card.dart';

/// A loading placeholder with exactly the height of a [ProfileCard] of the
/// same configuration ([actionCount], [interest], [details], ...). Give it a
/// [width] in a strip; in a grid cell leave it null to fill the cell.
///
/// [onlinePill] and [favourite] draw bones where the real card has its Online
/// pill and its heart (same positions, no change of size).
class ProfileCardSkeleton extends StatelessWidget {
  const ProfileCardSkeleton({
    this.width,
    this.actionCount = 0,
    this.interest = false,
    this.details = const [],
    this.reserveActionRow = false,
    this.photoAspectRatio = ProfileCardMetrics.photoAspect,
    this.onlinePill = false,
    this.favourite = false,
    super.key,
  });

  final double? width;
  final int actionCount;
  final bool interest;
  final List<ProfileCardDetail> details;
  final bool reserveActionRow;
  final double photoAspectRatio;
  final bool onlinePill;
  final bool favourite;

  @override
  Widget build(BuildContext context) {
    final fixed = width;
    if (fixed != null) return _build(context, fixed);
    return LayoutBuilder(
      builder: (context, constraints) => _build(context, constraints.maxWidth),
    );
  }

  Widget _build(BuildContext context, double cardWidth) {
    final detailHeights = ProfileCardMetrics.detailHeights(
      context,
      cardWidth,
      details,
    );
    final height = ProfileCardMetrics.height(
      context,
      width: cardWidth,
      actionCount: actionCount,
      interest: interest,
      details: details,
      reserveActionRow: reserveActionRow,
      photoAspectRatio: photoAspectRatio,
    );
    final rowHeight = ProfileCardMetrics.actionRowHeight(
      cardWidth,
      actionCount: actionCount,
      interest: interest,
      reserve: reserveActionRow,
    );
    final hasBelow = detailHeights.isNotEmpty || rowHeight > 0;
    return SizedBox(
      width: cardWidth,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: Glass.fill,
          borderRadius: BorderRadius.circular(ProfileCardMetrics.radius),
          border: Border.all(color: Glass.borderStrong),
          boxShadow: Glass.glow(),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ProfileCardMetrics.inset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: photoAspectRatio,
                child: _photo(hasBelow),
              ),
              if (detailHeights.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    ProfileCardMetrics.detailsSide,
                    ProfileCardMetrics.detailsTop,
                    ProfileCardMetrics.detailsSide,
                    ProfileCardMetrics.detailsBottom,
                  ),
                  child: Column(
                    children: [
                      for (var i = 0; i < detailHeights.length; i++) ...[
                        if (i > 0)
                          const SizedBox(height: ProfileCardMetrics.detailsGap),
                        SizedBox(
                          height: detailHeights[i],
                          child: const Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: FractionallySizedBox(
                              widthFactor: .7,
                              child: SkeletonLine(height: 10),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              if (rowHeight > 0)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    ProfileCardMetrics.actionSide,
                    details.isEmpty ? ProfileCardMetrics.actionsTop : 0,
                    ProfileCardMetrics.actionSide,
                    0,
                  ),
                  child: _actions(cardWidth, rowHeight),
                ),
              if (hasBelow)
                const SizedBox(height: ProfileCardMetrics.bottomPadding),
            ],
          ),
        ),
      ),
    );
  }

  Widget _photo(bool hasBelow) {
    final photo = ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: const Radius.circular(ProfileCardMetrics.photoTopRadius),
        bottom: Radius.circular(
          hasBelow
              ? ProfileCardMetrics.photoRadius
              : ProfileCardMetrics.photoTopRadius,
        ),
      ),
      child: const LoadingSkeleton(height: double.infinity, radius: 0),
    );
    if (!onlinePill && !favourite) return photo;
    return Stack(
      fit: StackFit.expand,
      children: [
        photo,
        // The same row, at the same place, as the real card's overlays.
        Positioned(
          top: 3,
          left: 8,
          right: 2,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: onlinePill
                      ? const _PillBone()
                      : const SizedBox(height: ProfileCardMetrics.tap),
                ),
              ),
              if (favourite)
                const SizedBox.square(
                  dimension: ProfileCardMetrics.tap,
                  child: Center(child: _HeartBone()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actions(double cardWidth, double rowHeight) {
    if (actionCount == 0) return SizedBox(height: rowHeight);
    if (interest) {
      return SizedBox(
        height: rowHeight,
        child: Row(
          children: [
            const Expanded(
              child: LoadingSkeleton(
                height: ProfileCardMetrics.visual,
                radius: ProfileCardMetrics.visual / 2,
              ),
            ),
            for (var i = 1; i < actionCount; i++)
              const SizedBox.square(
                dimension: ProfileCardMetrics.tap,
                child: Center(
                  child: SkeletonCircle(size: ProfileCardMetrics.visual),
                ),
              ),
          ],
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.spaceEvenly,
      children: [
        for (var i = 0; i < actionCount; i++)
          const SizedBox.square(
            dimension: ProfileCardMetrics.tap,
            child: Center(
              child: SkeletonCircle(size: ProfileCardMetrics.visual),
            ),
          ),
      ],
    );
  }
}

/// The Online pill: a dark pill with a dot and a bar for "Online".
class _PillBone extends StatelessWidget {
  const _PillBone();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: ProfileCardTokens.pillScrim,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SkeletonCircle(size: 8),
          const SizedBox(width: 5),
          Flexible(
            child: SkeletonText(
              appText.discoveryOnlineBadge,
              maxLines: 1,
              style: Styles.quicksand12Medium,
              barFactor: .5,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The heart: a dark 42 circle with a faint outline heart, in the 48 tap box.
class _HeartBone extends StatelessWidget {
  const _HeartBone();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(color: Color(0x66000000), shape: BoxShape.circle),
    child: SizedBox.square(
      dimension: ProfileCardMetrics.visual,
      child: Icon(
        Icons.favorite_border_rounded,
        size: 24,
        color: Color(0x73FFFFFF),
      ),
    ),
  );
}

/// [rows] x [columns] card placeholders sharing one shimmer, announced as
/// [label] ("Loading…" by default). Every cell has the same configuration
/// as the real cards.
class ProfileCardGridSkeleton extends StatelessWidget {
  const ProfileCardGridSkeleton({
    required this.columns,
    this.rows = 2,
    this.spacing = 12,
    this.actionCount = 0,
    this.interest = false,
    this.details = const [],
    this.label,
    this.boneColor,
    super.key,
  });

  final int columns;

  /// Overrides the bone color of the group (see [SkeletonShimmer.color]).
  final Color? boneColor;

  /// What screen readers announce; defaults to "Loading…".
  final String? label;
  final int rows;
  final double spacing;
  final int actionCount;
  final bool interest;
  final List<ProfileCardDetail> details;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label ?? appText.commonLoading,
    child: ExcludeSemantics(
      child: SkeletonShimmer(
        color: boneColor,
        child: Column(
          children: [
            for (var r = 0; r < rows; r++) ...[
              if (r > 0) SizedBox(height: spacing),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) SizedBox(width: spacing),
                    Expanded(
                      child: ProfileCardSkeleton(
                        actionCount: actionCount,
                        interest: interest,
                        details: details,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
