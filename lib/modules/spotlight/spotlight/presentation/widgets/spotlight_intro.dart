import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/glass/glass_icon_badge.dart';
import '../../../../../shared/widgets/page_skeleton.dart';

/// What Spotlight is, in plain words, and the three steps to get it (boys).
class SpotlightIntro extends StatelessWidget {
  const SpotlightIntro({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return GlassCard(
      glow: !inPageSkeleton(context),
      gradient: Glass.heroFill,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconBadge(),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    text.spotlightIntroTitle,
                    style: Styles.quicksand18Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text.spotlightIntroText,
            style: Styles.quicksand14.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            text.spotlightHowItWorks,
            style: Styles.quicksand13Bold.copyWith(color: Palette.eyebrow),
          ),
          const SizedBox(height: 10),
          _Step(
            number: 1,
            title: text.spotlightStepPickTitle,
            detail: text.spotlightStepPickText,
          ),
          _Step(
            number: 2,
            title: text.spotlightStepPayTitle,
            detail: text.spotlightStepPayText,
          ),
          _Step(
            number: 3,
            title: text.spotlightStepShineTitle,
            detail: text.spotlightStepShineText,
            last: true,
          ),
          const SizedBox(height: 12),
          _Note(
            icon: Icons.verified_outlined,
            text: text.spotlightEligibleNote,
          ),
        ],
      ),
    );
  }
}

/// Girls cannot buy Spotlight: who picks the featured girl, and how to
/// improve the chances.
class SpotlightGirlInfo extends StatelessWidget {
  const SpotlightGirlInfo({super.key});

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    return GlassCard(
      glow: !inPageSkeleton(context),
      gradient: Glass.heroFill,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _IconBadge(),
              const SizedBox(width: 12),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    text.spotlightGirlTitle,
                    style: Styles.quicksand18Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text.spotlightGirlInfo,
            style: Styles.quicksand14.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 16),
          Text(
            text.spotlightGirlTipsTitle,
            style: Styles.quicksand13Bold.copyWith(color: Palette.eyebrow),
          ),
          const SizedBox(height: 8),
          for (final (icon, tip) in [
            (Icons.photo_camera_outlined, text.spotlightGirlTipPhoto),
            (Icons.verified_outlined, text.spotlightGirlTipVerify),
            (Icons.location_on_outlined, text.spotlightGirlTipCity),
            (Icons.chat_bubble_outline_rounded, text.spotlightGirlTipActive),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _Note(icon: icon, text: tip),
            ),
        ],
      ),
    );
  }
}

/// The pink sparkle badge of the cards. While a skeleton draws it, it is one
/// plain bone: a bone cannot be made of a widget that paints a blurred glow.
class _IconBadge extends StatelessWidget {
  const _IconBadge();

  @override
  Widget build(BuildContext context) => inPageSkeleton(context)
      ? const SkeletonBone(
          child: SizedBox.square(
            dimension: 46,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Palette.pink,
              ),
            ),
          ),
        )
      : const GlassIconBadge(
          icon: Icons.auto_awesome_rounded,
          color: Palette.pink,
          size: 46,
        );
}

/// One numbered step, joined to the next by a thin line.
class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.detail,
    this.last = false,
  });

  final int number;
  final String title;
  final String detail;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              SkeletonBone(
                child: Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: Palette.gradient,
                    boxShadow: inPageSkeleton(context)
                        ? null
                        : Glass.glow(alpha: .35, blur: 10),
                  ),
                  child: Text(
                    '$number',
                    style: Styles.quicksand13Bold.copyWith(
                      color: Palette.white,
                    ),
                  ),
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: Glass.hairline,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 14, top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Styles.quicksand15Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: Styles.quicksand13.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 18, color: Palette.violet),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: Styles.quicksand13.copyWith(
            color: AppColors.of(context).textPrimary,
          ),
        ),
      ),
    ],
  );
}
