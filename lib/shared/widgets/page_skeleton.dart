import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/text/text.dart';
import '../style/palette.dart';
import 'skeletons.dart';

/// A loading skeleton that IS the page: draws the page's real widgets, filled
/// with placeholder content, and paints them as shimmering bones, so the
/// loading view has exactly the layout of the loaded one.
///
/// How to use it:
///
/// 1. Build the loaded body as a reusable widget/method that only needs the
///    data (a member, a list of items), not the Bloc state.
/// 2. In the loading state, build it again with *placeholder data* and wrap it:
///    `PageSkeleton(child: _profile(context, placeholderMember))`.
/// 3. Placeholder data is layout-only UI content: keep it in the presentation
///    layer next to the page, named as such (`...Placeholder`), with realistic
///    text lengths so lines have the width of real ones. Leave photo URLs
///    empty so no request is made (the photo fallback is painted as a bone).
///
/// Text, icons and images become bones on their own. Backgrounds, borders and
/// glows (cards, glass) are drawn as they are, so they stay where they will be.
/// For a widget whose fill should be one solid bone (a gradient button, a
/// round action, a tag, a photo) wrap its painted part in [SkeletonBone]; the
/// shared photo, avatar, pill and profile card widgets already do.
///
/// What a skeleton guarantees: it ignores pointers and focus, hides the
/// placeholder content from screen readers and announces "Loading…" once (a
/// page with several skeletons gives all but one `label: ''`, which makes
/// that one silent). The
/// shimmer matches [SkeletonShimmer] (same bone color and highlight, same
/// period) and is static under `MediaQuery.disableAnimationsOf` and when
/// [Skeletons.animate] is false (tests).
///
/// Do not put anything inside that needs a live Bloc or starts a request; the
/// content is never interactive.
class PageSkeleton extends StatelessWidget {
  const PageSkeleton({
    required this.child,
    this.label,
    this.boneColor,
    super.key,
  });

  final Widget child;

  /// What screen readers announce; defaults to "Loading…". An empty label
  /// makes this skeleton silent, for a page whose other skeleton announces.
  final String? label;

  /// Overrides the bone color (see [SkeletonShimmer.color]); null uses the
  /// enclosing [SkeletonBones]/[SkeletonShimmer] color, else
  /// [Skeletons.glassBone].
  final Color? boneColor;

  @override
  Widget build(BuildContext context) {
    final bone = boneColor ?? Skeletons.boneColor(context);
    final animate =
        Skeletons.animate &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final PaintingEffect effect;
    if (animate) {
      // The look of SkeletonShimmer: the bone with a faint eyebrow-violet
      // band (16%, or 10% on a custom bone color) sweeping diagonally.
      final highlight = Color.lerp(
        bone,
        Palette.eyebrow.withValues(alpha: bone.a),
        boneColor == null ? .16 : .10,
      )!;
      effect = RawShimmerEffect(
        colors: [bone, highlight, bone],
        stops: const [.35, .5, .65],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        lowerBound: -1.5,
        upperBound: 1.5,
        duration: Skeletons.period,
      );
    } else {
      effect = SolidColorEffect(color: bone);
    }
    final bones = ExcludeSemantics(
      child: ExcludeFocus(
        child: Skeletonizer(
          effect: effect,
          ignorePointers: true,
          ignoreContainers: false,
          // Lines keep the width the real text has.
          justifyMultiLineText: false,
          enableSwitchAnimation: false,
          child: child,
        ),
      ),
    );
    final announced = label ?? appText.commonLoading;
    return announced.isEmpty
        ? bones
        : Semantics(label: announced, child: bones);
  }
}

/// Paints [child] as ONE solid rounded bone while a [PageSkeleton] draws it
/// (everything it paints is united into one shape, so a gradient fill, a
/// border, an icon and a label become a single bone); outside a skeleton it
/// is [child], unchanged. [radius] defaults to a full pill/circle; pass 0 for a
/// photo (a parent `ClipRRect` still clips it: the bone is drawn on the
/// parent canvas) and 999 for an avatar.
class SkeletonBone extends StatelessWidget {
  const SkeletonBone({required this.child, this.radius = 999, super.key});

  final Widget child;
  final double radius;

  @override
  Widget build(BuildContext context) =>
      Skeleton.unite(borderRadius: BorderRadius.circular(radius), child: child);
}

/// Whether a [PageSkeleton] is drawing the widgets below [context]. Use it to
/// leave out what would show through a translucent bone (a glow painted under
/// a fill that is a photo or a button).
bool inPageSkeleton(BuildContext context) =>
    Skeletonizer.maybeOf(context)?.enabled ?? false;

/// Paints nothing while a [PageSkeleton] draws it; outside a skeleton it is
/// [child], unchanged. For decoration laid over a photo (a darkening
/// gradient) that would otherwise stack another bone layer on the photo bone.
class SkeletonIgnore extends StatelessWidget {
  const SkeletonIgnore({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => Skeleton.ignore(child: child);
}
