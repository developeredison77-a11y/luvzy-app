import 'package:flutter/material.dart';

import '../../../../stories/rail/presentation/widgets/story_ring_tile.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/luvzy_tabs.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../shared/widgets/skeletons.dart';
import 'active_member_tile.dart';

/// Placeholders for the sections of a girl's Home. Each mirrors the section
/// it stands for (same texts, text styles, gaps and paddings), so it takes
/// the height the section will and nothing jumps when the data arrives. They
/// draw bones only: put them inside a `SkeletonShimmer` (see
/// `HomeSkeletonStyle`).

/// The small upper-case label above a heading, as bars. Mirrors `Eyebrow`.
class HomeEyebrowSkeleton extends StatelessWidget {
  const HomeEyebrowSkeleton(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final latin = Localizations.localeOf(context).languageCode == 'en';
    return SkeletonText(
      latin ? text.toUpperCase() : text,
      style: Styles.quicksandDynamic(
        size: 11,
        weight: FontWeight.w700,
        color: Palette.eyebrow,
        letterSpacing: latin ? 1.8 : 0,
      ),
      widthFactor: .8,
    );
  }
}

/// The count pill and "View all" link row of a section, as bones. The link is
/// reserved even when the real row ends up without one, as the row is taller
/// with it. Mirrors the `Wrap` under a section header.
class HomePillRowSkeleton extends StatelessWidget {
  const HomePillRowSkeleton({
    required this.pillLabel,
    required this.linkLabel,
    this.dot = false,
    super.key,
  });

  final String pillLabel;
  final String linkLabel;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Glass.pillFill,
            borderRadius: BorderRadius.circular(Glass.pillRadius),
            border: Border.all(color: Glass.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dot) ...[
                  const SkeletonCircle(size: 8),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: SkeletonText(
                    pillLabel,
                    style: Styles.quicksand12Bold,
                    widthFactor: .9,
                  ),
                ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: Padding(
            // A text button's own padding.
            padding: const EdgeInsets.symmetric(horizontal: 12),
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
                  size: 17,
                  color: Skeletons.boneColor(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The welcome card and "Today's Activity", for a girl (no random call).
/// Mirrors `HomeHero`.
class GirlHeroSkeleton extends StatelessWidget {
  const GirlHeroSkeleton({required this.firstName, super.key});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final bone = Skeletons.boneColor(context);
    final rows = [
      (icon: Icons.circle, size: 10.0),
      (icon: Icons.favorite_rounded, size: 18.0),
      (icon: Icons.chat_bubble_outline_rounded, size: 18.0),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: Glass.fill,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Glass.borderStrong),
            boxShadow: Glass.glow(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HomeEyebrowSkeleton(text.homeHeroEyebrow),
              const SizedBox(height: 8),
              SkeletonText(
                text.homeHeroGreeting(firstName),
                style: Styles.quicksand28Bold,
                barFactor: .72,
                widthFactor: .8,
              ),
              const SizedBox(height: 6),
              SkeletonText(
                text.homeHeroText,
                style: Styles.quicksand14,
                widthFactor: .95,
              ),
              const SizedBox(height: 16),
              SkeletonGhost(
                radius: 16,
                child: AppOutlineButton(
                  label: text.homeHeroExplore,
                  icon: Icons.explore_outlined,
                  onPressed: null,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          decoration: BoxDecoration(
            gradient: Glass.fill,
            borderRadius: BorderRadius.circular(Glass.cardRadius),
            border: Border.all(color: Glass.border),
            boxShadow: Glass.glow(),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.bolt_rounded, size: 18, color: bone),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SkeletonText(
                        text.homeTodayActivity,
                        style: Styles.quicksand16Bold,
                        barFactor: .7,
                        widthFactor: .95,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              for (final row in rows)
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SkeletonCircle(size: row.size),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SkeletonLine(width: 120),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, size: 20, color: bone),
                    ],
                  ),
                ),
              const SizedBox(height: 2),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: SkeletonText(
                  text.homeTodayActivityFoot,
                  style: Styles.quicksand11,
                  widthFactor: .85,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The strip of tiles under the pill row, sized like the real strip.
class HomeActiveStripSkeleton extends StatelessWidget {
  const HomeActiveStripSkeleton({required this.forGirl, super.key});

  /// The viewer is a girl (the tiles are boys).
  final bool forGirl;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ActiveStrip.height(context),
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(width: ActiveStrip.gap),
      itemBuilder: (_, _) => ActiveMemberTileSkeleton(forGirl: forGirl),
    ),
  );
}

/// "Active Boys": header, pill row and strip. Mirrors `HomeActiveSection`.
class GirlActiveSectionSkeleton extends StatelessWidget {
  const GirlActiveSectionSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const SkeletonCircle(size: 8),
            const SizedBox(width: 8),
            Flexible(
              child: SkeletonText(
                text.discoveryOnlineEyebrow,
                style: Styles.quicksandDynamic(
                  size: 11,
                  weight: FontWeight.w700,
                  color: Palette.eyebrow,
                  letterSpacing: 1.6,
                ),
                widthFactor: .8,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SkeletonText(
          text.homeActiveBoysTitle,
          style: Styles.quicksand22Bold,
          barFactor: .72,
          widthFactor: .9,
        ),
        const SizedBox(height: 2),
        SkeletonText(text.homeActiveText, style: Styles.quicksand12),
        const SizedBox(height: 10),
        HomePillRowSkeleton(
          pillLabel: text.homeActiveCount(0),
          linkLabel: text.homeViewAllOnline,
          dot: true,
        ),
        const SizedBox(height: 6),
        const HomeActiveStripSkeleton(forGirl: true),
      ],
    );
  }
}

/// The stories block under its eyebrow: title, subtitle, the two filter
/// chips, the strip and the note line under it. Mirrors the standard
/// `StoriesRail`.
class HomeStoriesSkeleton extends StatelessWidget {
  const HomeStoriesSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    // The real tabs, laid out invisibly: same size and shape.
    Widget chip(String label, {required bool selected}) => SkeletonGhost(
      radius: 16,
      child: LuvzyTabPill(label: label, selected: selected, onTap: () {}),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HomeEyebrowSkeleton(text.homeStoriesEyebrow),
        const SizedBox(height: 6),
        SkeletonText(
          text.storiesSectionTitle,
          style: Styles.quicksand18Bold,
          barFactor: .72,
          widthFactor: .9,
        ),
        SkeletonText(text.storiesSectionSubtitle, style: Styles.quicksand11),
        const SizedBox(height: 11),
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(child: chip(text.storiesFilterAll, selected: true)),
              const SizedBox(width: 10),
              Expanded(
                child: chip(text.storiesFilterFavourites, selected: false),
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

/// The Spotlight area for a girl: the card a status or featured member
/// would fill, without the booking button. For boys, [canBook] adds it.
class HomeSpotlightSkeleton extends StatelessWidget {
  const HomeSpotlightSkeleton({required this.canBook, super.key});

  final bool canBook;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: Glass.fill,
        borderRadius: BorderRadius.circular(Glass.cardRadius),
        border: Border.all(color: Glass.border),
        boxShadow: Glass.glow(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const SkeletonCircle(size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: HomeEyebrowSkeleton(text.homeSpotlightPromoEyebrow),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SkeletonText(
            text.homeSpotlightPromoTitle,
            style: Styles.quicksand20Bold,
            barFactor: .72,
            widthFactor: .9,
          ),
          const SizedBox(height: 4),
          SkeletonText(text.homeSpotlightPromoText, style: Styles.quicksand13),
          if (canBook) ...[
            const SizedBox(height: 12),
            SkeletonGhost(
              radius: 16,
              child: GradientButton(
                label: text.homeSpotlightGetFeatured,
                icon: Icons.arrow_forward_rounded,
                onPressed: null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The two detail lines of a liked card, for the placeholder's height.
const homeLikedSkeletonDetails = [
  ProfileCardDetail('Liked you', emphasis: true),
  ProfileCardDetail('City · 1h ago'),
];

/// "Liked you": heart, title and text, pill row and the grid. Mirrors
/// `HomeLikedSection`.
class GirlLikedSkeleton extends StatelessWidget {
  const GirlLikedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.favorite_rounded,
                size: 26,
                color: Skeletons.boneColor(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonText(
                    text.homeLikedTitle,
                    style: Styles.quicksand22Bold,
                    barFactor: .72,
                    widthFactor: .9,
                  ),
                  SkeletonText(text.homeLikedText, style: Styles.quicksand12),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        HomePillRowSkeleton(
          pillLabel: text.homeLikedCount(0),
          linkLabel: text.homeLikedViewAll,
        ),
        const SizedBox(height: 6),
        ProfileCardGridSkeleton(
          columns: 2,
          details: homeLikedSkeletonDetails,
          label: text.homeLikedLoading,
        ),
      ],
    );
  }
}
