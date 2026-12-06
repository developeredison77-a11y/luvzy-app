import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/skeletons.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../bloc/home_state.dart';

/// "Liked you": the newest few members who liked the member or showed
/// interest, in a two column grid, with its own loading, error and empty
/// states.
class HomeLikedSection extends StatelessWidget {
  const HomeLikedSection({
    required this.section,
    required this.onRetry,
    required this.onViewAll,
    required this.onOpen,
    super.key,
  });

  final HomeSection<ReceivedLikesPage> section;
  final VoidCallback onRetry;
  final VoidCallback onViewAll;
  final void Function(ReceivedLike like) onOpen;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final total = switch (section) {
      HomeSectionReady<ReceivedLikesPage>(:final value) => value.total,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.favorite_rounded,
                color: Palette.pink,
                size: 26,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      text.homeLikedTitle,
                      style: Styles.quicksand22Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    text.homeLikedText,
                    style: Styles.quicksand12.copyWith(color: colors.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (section is HomeSectionLoading<ReceivedLikesPage>)
              const LoadingSkeleton(width: 90, height: 28, radius: 14)
            else if (total != null)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.divider),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    text.homeLikedCount(total),
                    style: Styles.quicksand12Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            if (total != null && total > 0)
              TextButton.icon(
                onPressed: onViewAll,
                style: TextButton.styleFrom(
                  foregroundColor: Palette.violet,
                  minimumSize: const Size(0, 48),
                ),
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                label: Text(text.homeLikedViewAll),
              ),
          ],
        ),
        const SizedBox(height: 6),
        switch (section) {
          HomeSectionLoading<ReceivedLikesPage>() => _loading(context),
          HomeSectionFailed<ReceivedLikesPage>() => _error(context),
          HomeSectionReady<ReceivedLikesPage>(:final value) =>
            value.items.isEmpty ? _empty(context) : _grid(context, value),
        },
      ],
    );
  }

  Widget _grid(BuildContext context, ReceivedLikesPage page) {
    final items = page.items;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _LikedCard(
                    like: items[i],
                    onTap: () => onOpen(items[i]),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: i + 1 < items.length
                      ? _LikedCard(
                          like: items[i + 1],
                          onTap: () => onOpen(items[i + 1]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _loading(BuildContext context) => Semantics(
    label: appText.homeLikedLoading,
    child: SkeletonShimmer(
      child: Column(
        children: [
          for (var row = 0; row < 2; row++) ...[
            if (row > 0) const SizedBox(height: 12),
            const Row(
              children: [
                Expanded(child: _LikedCardSkeleton()),
                SizedBox(width: 12),
                Expanded(child: _LikedCardSkeleton()),
              ],
            ),
          ],
        ],
      ),
    ),
  );

  Widget _error(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appText.homeLikedError,
              style: Styles.quicksand14.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: 10),
            AppOutlineButton(
              label: appText.homeTryAgain,
              icon: Icons.refresh_rounded,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      liveRegion: true,
      child: _Panel(
        child: Column(
          children: [
            const Icon(
              Icons.favorite_border_rounded,
              size: 34,
              color: Palette.pink,
            ),
            const SizedBox(height: 10),
            Text(
              appText.homeLikedEmpty,
              textAlign: TextAlign.center,
              style: Styles.quicksand13.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.divider),
      ),
      child: child,
    );
  }
}

/// How long ago a like arrived, in the short form the stories use.
String likedAgo(AppText text, DateTime? at, {DateTime? now}) {
  if (at == null) return text.homeLikedRecently;
  final diff = (now ?? DateTime.now()).difference(at);
  if (diff.inMinutes < 1) return text.storiesViewerJustNow;
  if (diff.inMinutes < 60) return text.storiesViewerMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return text.storiesViewerHoursAgo(diff.inHours);
  return text.storiesViewerDaysAgo(diff.inDays);
}

class _LikedCard extends StatelessWidget {
  const _LikedCard({required this.like, required this.onTap});

  final ReceivedLike like;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final colors = AppColors.of(context);
    final member = like.profile;
    final reason = switch (like.reason) {
      LikeReason.mutualLike => '♥ ${text.discoveryLikesReasonMutualLike}',
      LikeReason.mutualInterest =>
        '✦ ${text.discoveryLikesReasonMutualInterest}',
      LikeReason.likedAndInterested =>
        '♥ ${text.discoveryLikesReasonLikedInterested}',
      LikeReason.liked => '♥ ${text.discoveryLikesReasonLiked}',
      LikeReason.interested => '✦ ${text.discoveryLikesReasonInterested}',
    };
    final age = member.age;
    final title = age == null ? member.name : '${member.name}, $age';
    final ago = likedAgo(text, like.receivedAt);
    final detail = [if (member.city.isNotEmpty) member.city, ago].join(' · ');
    return Semantics(
      button: true,
      label: text.homeLikedCardLabel(title, reason),
      excludeSemantics: true,
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    MemberPhoto(name: member.name, photoUrl: member.photoUrl),
                    if (member.online)
                      PositionedDirectional(
                        start: 8,
                        top: 8,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xCC211839),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox.square(
                                  dimension: 8,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: Palette.good,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  text.discoveryOnlineBadge,
                                  style: Styles.quicksand10.copyWith(
                                    color: Palette.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand11Bold.copyWith(
                        color: like.likedYou ? Palette.pink : Palette.violet,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: title),
                          if (member.verified) const TextSpan(text: ' ✓'),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand14Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand11.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LikedCardSkeleton extends StatelessWidget {
  const _LikedCardSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: LoadingSkeleton(height: 0, radius: 0),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(10, 10, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLine(width: 80, height: 10),
                SizedBox(height: 8),
                SkeletonLine(width: 110),
                SizedBox(height: 8),
                SkeletonLine(width: 90, height: 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
