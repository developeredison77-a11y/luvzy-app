import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../discovery/domain/entities/received_like.dart';
import '../bloc/home_state.dart';
import 'home_placeholders.dart';
import 'home_skeleton_style.dart';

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
    final loading = section is HomeSectionLoading<ReceivedLikesPage>;
    // Loading draws the real pill row and grid with placeholder members.
    final shown = loading
        ? HomeSectionReady(HomePlaceholders.likes())
        : section;
    final total = switch (shown) {
      HomeSectionReady<ReceivedLikesPage>(:final value) => value.total,
      _ => null,
    };
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (total != null)
              SkeletonBone(
                radius: Glass.pillRadius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Glass.pillFill,
                    borderRadius: BorderRadius.circular(Glass.pillRadius),
                    border: Border.all(color: Glass.border),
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
        switch (shown) {
          HomeSectionLoading<ReceivedLikesPage>() => const SizedBox.shrink(),
          HomeSectionFailed<ReceivedLikesPage>() => _error(context),
          HomeSectionReady<ReceivedLikesPage>(:final value) =>
            value.items.isEmpty ? _empty(context) : _grid(context, value),
        },
      ],
    );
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
        if (loading)
          HomeSkeletonStyle.part(context, body, label: text.homeLikedLoading)
        else
          body,
      ],
    );
  }

  Widget _grid(BuildContext context, ReceivedLikesPage page) {
    final items = page.items;
    return ProfileCardGrid(
      columns: 2,
      count: items.length,
      builder: (context, i) =>
          _LikedCard(like: items[i], onTap: () => onOpen(items[i])),
    );
  }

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
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: Glass.fill,
        borderRadius: BorderRadius.circular(Glass.cardRadius),
        border: Border.all(color: Glass.border),
        boxShadow: Glass.glow(),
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
    return ProfileCard(
      name: member.name,
      title: title,
      age: age,
      photoUrl: member.photoUrl,
      verified: member.verified,
      online: member.online,
      onOpen: onTap,
      openLabel: text.homeLikedCardLabel(title, reason),
      details: [
        ProfileCardDetail(
          reason,
          color: like.likedYou
              ? ProfileCardTokens.heart
              : ProfileCardTokens.verified,
          emphasis: true,
        ),
        ProfileCardDetail(detail),
      ],
    );
  }
}
