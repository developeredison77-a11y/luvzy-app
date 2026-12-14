import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../../stories/rail/presentation/widgets/story_ring_tile.dart';
import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/glass.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../../shared/widgets/skeletons.dart';
import 'boy_active_card.dart';
import 'boy_home_parts.dart';
import 'boy_home_random_card.dart';
import 'boy_home_tokens.dart';
import 'boy_home_welcome.dart';

/// The two detail lines of a liked card, for the placeholder's height.
const boyLikedSkeletonDetails = [
  ProfileCardDetail('Liked you', emphasis: true),
  ProfileCardDetail('City · 1h ago'),
];

/// Placeholders for the sections of the boy's Home. Each mirrors the section
/// it stands for (same texts, text styles, gaps and paddings), so it takes
/// the height the section will and nothing jumps when the data arrives. They
/// draw bones only: put them inside a `SkeletonShimmer` (see
/// `HomeSkeletonStyle`).

/// The welcome: eyebrow, greeting, intro and the two buttons.
class BoyWelcomeSkeleton extends StatelessWidget {
  const BoyWelcomeSkeleton({required this.firstName, super.key});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonText(
          text.homeHeroEyebrow,
          style: BoyEyebrow.style,
          widthFactor: .8,
        ),
        const SizedBox(height: 4),
        LayoutBuilder(
          builder: (context, constraints) => SkeletonText(
            text.homeHeroGreeting(firstName),
            style: BoyHomeWelcome.greetingStyle(constraints.maxWidth),
            barFactor: .74,
            widthFactor: .8,
          ),
        ),
        const SizedBox(height: 8),
        SkeletonText(
          text.homeHeroText,
          style: BoyBody.styleFor(15),
          widthFactor: .95,
        ),
        const SizedBox(height: BoyHomeTokens.gapM),
        BoyButtonPair.arrange(
          primaryLabel: text.homeHeroStartRandomCall,
          secondaryLabel: text.homeHeroExplore,
          primary: SkeletonGhost(
            radius: 16,
            child: BoyButtonPair.primaryButton(
              label: text.homeHeroStartRandomCall,
              icon: Icons.videocam_rounded,
              onPressed: null,
            ),
          ),
          secondary: SkeletonGhost(
            radius: 16,
            child: BoyOutlineButton(
              label: text.homeHeroExplore,
              icon: Icons.explore_outlined,
              onPressed: null,
            ),
          ),
        ),
      ],
    );
  }
}

/// "Today's Activity": the card with a bolt and a title bar, three columns
/// (or stacked rows) of a dot, a count bar and a label bar, and a footer bar.
class BoyActivitySkeleton extends StatelessWidget {
  const BoyActivitySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final bone = Skeletons.boneColor(context);
    final items = [
      (icon: Icons.circle, size: 10.0, label: text.homeActivityGirlsOnline),
      (
        icon: Icons.favorite_rounded,
        size: 18.0,
        label: text.homeActivityLikedYou,
      ),
      (
        icon: LucideIcons.messageCircle,
        size: 18.0,
        label: text.homeActivityUnreadChats(0),
      ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(
        BoyHomeTokens.gapM,
        14,
        BoyHomeTokens.gapM,
        12,
      ),
      decoration: BoyHomeTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.bolt_rounded, size: 20, color: bone),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonText(
                    text.homeTodayActivity,
                    style: BoyTitle.styleFor(18),
                    barFactor: .7,
                    widthFactor: .95,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, constraints) {
              final layout = BoyHomeActivity.layoutFor(
                context,
                constraints.maxWidth,
                [for (final item in items) item.label],
              );
              if (layout.stacked) {
                return Column(
                  children: [
                    for (final item in items)
                      _Row(icon: item.icon, size: item.size, label: item.label),
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0)
                        const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          indent: 10,
                          endIndent: 10,
                          color: BoyHomeTokens.border,
                        ),
                      Expanded(
                        child: _Column(
                          icon: items[i].icon,
                          size: items[i].size,
                          label: items[i].label,
                          labelSize: layout.labelSize,
                          maxLines: layout.oneLine ? 1 : 2,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const Divider(height: 16, color: BoyHomeTokens.border),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SkeletonText(
              text.homeTodayActivityFoot,
              style: Styles.quicksand12Medium,
              widthFactor: .85,
            ),
          ),
        ],
      ),
    );
  }
}

/// The count's slot: as tall as the count's own text line, a bar inside.
Widget _count(BuildContext context, TextStyle style) => SizedBox(
  height: boyLineHeight(context, style),
  child: const Align(
    alignment: AlignmentDirectional.centerStart,
    child: SkeletonLine(width: 28, height: 18),
  ),
);

class _Column extends StatelessWidget {
  const _Column({
    required this.icon,
    required this.size,
    required this.label,
    required this.labelSize,
    required this.maxLines,
  });

  final IconData icon;
  final double size;
  final String label;
  final double labelSize;
  final int maxLines;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 64),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SkeletonCircle(size: size),
              const SizedBox(width: 8),
              Flexible(
                child: _count(
                  context,
                  Styles.quicksand24Bold.copyWith(
                    color: BoyHomeTokens.text,
                    height: 1.1,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          SkeletonText(
            label,
            textAlign: TextAlign.center,
            maxLines: maxLines,
            widthFactor: .9,
            style: Styles.quicksandDynamic(
              size: labelSize,
              weight: FontWeight.w600,
              color: BoyHomeTokens.muted,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.size, required this.label});

  final IconData icon;
  final double size;
  final String label;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: BoyHomeTokens.tap),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SkeletonCircle(size: size),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 44,
          child: _count(
            context,
            Styles.quicksand18Bold.copyWith(color: BoyHomeTokens.text),
          ),
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SkeletonText(
              label,
              style: Styles.quicksand14SemiBold,
              widthFactor: .9,
            ),
          ),
        ),
        Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: Skeletons.boneColor(context),
        ),
      ],
    ),
  );
}

/// The header of a section: [eyebrow] (with a dot when [dot]), the title and
/// the body, as bars. Mirrors `BoySectionHeader`.
class BoySectionHeaderSkeleton extends StatelessWidget {
  const BoySectionHeaderSkeleton({
    required this.title,
    required this.body,
    this.eyebrow,
    this.dot = false,
    this.leading,
    super.key,
  });

  final String? eyebrow;
  final String title;
  final String body;
  final bool dot;

  /// An icon beside the title block (the Liked You heart).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final eyebrow = this.eyebrow;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Row(
            children: [
              if (dot) ...[
                const SkeletonCircle(size: 8),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: SkeletonText(
                  eyebrow,
                  style: BoyEyebrow.style,
                  widthFactor: .75,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
        SkeletonText(
          title,
          style: BoyTitle.styleFor(24),
          barFactor: .72,
          widthFactor: .9,
        ),
        const SizedBox(height: 6),
        SkeletonText(body, style: BoyBody.styleFor(14)),
      ],
    );
    final leading = this.leading;
    if (leading == null) return column;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 1), child: leading),
        const SizedBox(width: 10),
        Expanded(child: column),
      ],
    );
  }
}

/// The count pill and the "View all" link of a section, as bones. The link
/// is reserved even when the real row ends up without one (no members), as
/// the row is taller with it.
class BoyPillRowSkeleton extends StatelessWidget {
  const BoyPillRowSkeleton({
    required this.pillLabel,
    required this.linkLabel,
    this.dot = false,
    super.key,
  });

  final String pillLabel;
  final String linkLabel;
  final bool dot;

  @override
  Widget build(BuildContext context) => BoyPillRow(
    pill: DecoratedBox(
      decoration: BoxDecoration(
        color: Glass.pillFill,
        borderRadius: BorderRadius.circular(Glass.pillRadius),
        border: Border.all(color: Glass.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot) ...[
              const SkeletonCircle(size: 8),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: SkeletonText(
                pillLabel,
                style: Styles.quicksand13Bold,
                widthFactor: .9,
              ),
            ),
          ],
        ),
      ),
    ),
    link: SizedBox(
      height: BoyHomeTokens.tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SkeletonText(
                linkLabel,
                style: Styles.quicksand14Bold,
                widthFactor: .85,
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_rounded,
              size: 18,
              color: Skeletons.boneColor(context),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The Active Girls strip: three cards sized like the real ones, with the
/// pill and the heart. Draws the strip bleeding past the page padding like
/// the real strip, [width] being the card width and [contentWidth] the
/// width of the section.
class BoyActiveStripSkeleton extends StatelessWidget {
  const BoyActiveStripSkeleton({
    required this.width,
    required this.contentWidth,
    super.key,
  });

  final double width;
  final double contentWidth;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: BoyActiveStrip.height(context, width),
    child: OverflowBox(
      minWidth: contentWidth + 2 * BoyActiveStrip.bleed,
      maxWidth: contentWidth + 2 * BoyActiveStrip.bleed,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: BoyActiveStrip.bleed),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 3,
        separatorBuilder: (_, _) =>
            const SizedBox(width: BoyActiveStrip.spacing),
        itemBuilder: (_, _) => BoyActiveCardSkeleton(width: width),
      ),
    ),
  );
}

/// The whole Active Girls section: header, pill row and strip.
class BoyActiveSectionSkeleton extends StatelessWidget {
  const BoyActiveSectionSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BoySectionHeaderSkeleton(
          eyebrow: text.discoveryOnlineEyebrow,
          dot: true,
          title: text.homeActiveGirlsTitle,
          body: text.homeActiveText,
        ),
        const SizedBox(height: 12),
        BoyPillRowSkeleton(
          pillLabel: text.homeActiveCount(0),
          linkLabel: text.homeViewAllOnline,
          dot: true,
        ),
        const SizedBox(height: BoyHomeTokens.gap),
        LayoutBuilder(
          builder: (context, constraints) => BoyActiveStripSkeleton(
            width: BoyActiveStrip.tileWidth(constraints.maxWidth),
            contentWidth: constraints.maxWidth,
          ),
        ),
      ],
    );
  }
}

/// The random call card: icon tile, eyebrow, title, two text lines and the
/// button. Mirrors `BoyHomeRandomCard`.
class BoyRandomCardSkeleton extends StatelessWidget {
  const BoyRandomCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Container(
      padding: const EdgeInsets.all(BoyHomeTokens.gapM),
      decoration: BoyHomeTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow =
                  constraints.maxWidth < BoyHomeRandomCard.narrowBelow;
              const tile = LoadingSkeleton(
                width: BoyHomeTokens.tap,
                height: BoyHomeTokens.tap,
                radius: BoyHomeTokens.radiusSmall,
              );
              final eyebrow = SkeletonText(
                text.homeRandomEyebrow,
                style: BoyEyebrow.style,
                widthFactor: .8,
              );
              final title = SkeletonText(
                text.homeRandomTitle,
                style: BoyTitle.styleFor(22),
                barFactor: .72,
                widthFactor: .9,
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    eyebrow,
                    const SizedBox(height: BoyHomeTokens.gap),
                    Row(
                      children: [
                        tile,
                        const SizedBox(width: 12),
                        Expanded(child: title),
                      ],
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  tile,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [eyebrow, const SizedBox(height: 4), title],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          SkeletonText(text.homeRandomText, style: BoyBody.styleFor(14)),
          const SizedBox(height: 6),
          SkeletonText(text.homeRandomNote, style: BoyBody.styleFor(13)),
          const SizedBox(height: BoyHomeTokens.gapM),
          SkeletonGhost(
            radius: 16,
            child: GradientButton(
              label: text.homeRandomFind,
              icon: Icons.videocam_rounded,
              onPressed: null,
            ),
          ),
        ],
      ),
    );
  }
}

Widget _tabGhost(String label, {required bool selected}) => SkeletonGhost(
  radius: 16,
  child: LuvzyTabPill(label: label, selected: selected, onTap: () {}),
);

/// The stories block under its eyebrow: title, subtitle, the two filter
/// segments, the strip and the note line under it. Mirrors the segmented
/// `StoriesRail`.
class BoyStoriesSkeleton extends StatelessWidget {
  const BoyStoriesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SkeletonText(
          text.homeStoriesEyebrow,
          style: BoyEyebrow.style,
          widthFactor: .8,
        ),
        const SizedBox(height: 6),
        SkeletonText(
          text.storiesSectionTitle,
          style: Styles.quicksand24Bold,
          barFactor: .72,
          widthFactor: .9,
        ),
        SkeletonText(text.storiesSectionSubtitle, style: Styles.quicksand13),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          // The real tabs, laid out invisibly: same size and shape.
          child: Row(
            children: [
              Expanded(child: _tabGhost(text.storiesFilterAll, selected: true)),
              const SizedBox(width: 10),
              Expanded(
                child: _tabGhost(text.storiesFilterFavourites, selected: false),
              ),
            ],
          ),
        ),
        const StoryStripSkeleton(),
        const SizedBox(height: 6),
        SkeletonText(
          text.storiesSectionReviewNote,
          style: Styles.quicksand11,
          barFactor: .7,
        ),
      ],
    );
  }
}

/// The Spotlight area, shaped like the promotion card it may become.
class BoySpotlightSkeleton extends StatelessWidget {
  const BoySpotlightSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Container(
      padding: const EdgeInsets.all(BoyHomeTokens.gapM),
      decoration: BoyHomeTokens.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SkeletonCircle(size: 22),
              const SizedBox(width: BoyHomeTokens.gap),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SkeletonText(
                    text.homeSpotlightPromoEyebrow,
                    style: BoyEyebrow.style,
                    widthFactor: .8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: BoyHomeTokens.gap),
          SkeletonText(
            text.homeSpotlightPromoTitle,
            style: BoyTitle.styleFor(20),
            maxLines: 2,
            barFactor: .72,
            widthFactor: .9,
          ),
          const SizedBox(height: 6),
          SkeletonText(
            text.homeSpotlightPromoText,
            style: BoyBody.styleFor(15),
          ),
          const SizedBox(height: BoyHomeTokens.gapM),
          SkeletonGhost(
            radius: 16,
            child: GradientButton(
              label: text.homeSpotlightGetFeatured,
              icon: Icons.arrow_forward_rounded,
              onPressed: null,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Liked you": the heart, title and body bars, the pill row and the grid.
class BoyLikedSkeleton extends StatelessWidget {
  const BoyLikedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BoySectionHeaderSkeleton(
          title: text.homeLikedTitle,
          body: text.homeLikedText,
          leading: Icon(
            Icons.favorite_rounded,
            size: 28,
            color: Skeletons.boneColor(context),
          ),
        ),
        const SizedBox(height: 12),
        BoyPillRowSkeleton(
          pillLabel: text.homeLikedCount(0),
          linkLabel: text.homeLikedViewAll,
        ),
        const SizedBox(height: BoyHomeTokens.gap),
        ProfileCardGridSkeleton(
          columns: 2,
          details: boyLikedSkeletonDetails,
          label: text.homeLikedLoading,
        ),
      ],
    );
  }
}
