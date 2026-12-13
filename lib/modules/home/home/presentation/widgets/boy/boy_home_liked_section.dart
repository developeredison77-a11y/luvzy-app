import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/style/text_styles.dart';
import '../../../../../../shared/widgets/gradient_button.dart';
import '../../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../../shared/widgets/profile_card/profile_card_grid.dart';
import '../../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../discovery/domain/entities/received_like.dart';
import '../../bloc/home_state.dart';
import '../home_liked_section.dart' show likedAgo;
import '../home_skeleton_style.dart';
import 'boy_home_parts.dart';
import 'boy_home_skeletons.dart';
import 'boy_home_tokens.dart';

/// "Liked you" on the boy's Home: the newest few members who liked him or
/// showed interest, in a two column grid, with its own loading, error and
/// compact empty states.
class BoyHomeLikedSection extends StatelessWidget {
  const BoyHomeLikedSection({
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
    final total = switch (section) {
      HomeSectionReady<ReceivedLikesPage>(:final value) => value.total,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BoySectionHeader(
          eyebrow: null,
          title: text.homeLikedTitle,
          body: text.homeLikedText,
          leading: const Icon(
            Icons.favorite_rounded,
            color: BoyHomeTokens.pink,
            size: 28,
          ),
        ),
        const SizedBox(height: 12),
        if (section is HomeSectionLoading<ReceivedLikesPage>)
          HomeSkeletonStyle.group(
            BoyPillRowSkeleton(
              pillLabel: text.homeLikedCount(0),
              linkLabel: text.homeLikedViewAll,
            ),
          )
        else if (total != null)
          BoyPillRow(
            pill: BoyPill(label: text.homeLikedCount(total)),
            link: total > 0
                ? BoyLink(label: text.homeLikedViewAll, onPressed: onViewAll)
                : null,
          ),
        const SizedBox(height: BoyHomeTokens.gap),
        switch (section) {
          HomeSectionLoading<ReceivedLikesPage>() => _loading(),
          HomeSectionFailed<ReceivedLikesPage>() => _error(),
          HomeSectionReady<ReceivedLikesPage>(:final value) =>
            value.items.isEmpty ? _empty() : _grid(value),
        },
      ],
    );
  }

  Widget _grid(ReceivedLikesPage page) {
    final items = page.items;
    return ProfileCardGrid(
      columns: 2,
      count: items.length,
      builder: (context, i) =>
          _LikedCard(like: items[i], onTap: () => onOpen(items[i])),
    );
  }

  Widget _loading() => ProfileCardGridSkeleton(
    columns: 2,
    details: boyLikedSkeletonDetails,
    label: appText.homeLikedLoading,
    boneColor: HomeSkeletonStyle.bone,
  );

  Widget _error() => Semantics(
    liveRegion: true,
    child: BoyPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            appText.homeLikedError,
            style: Styles.quicksand14.copyWith(color: BoyHomeTokens.text),
          ),
          const SizedBox(height: 12),
          AppOutlineButton(
            label: appText.homeTryAgain,
            icon: Icons.refresh_rounded,
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );

  Widget _empty() => Semantics(
    liveRegion: true,
    child: BoyPanel(
      child: Column(
        children: [
          const Icon(
            Icons.favorite_border_rounded,
            size: 32,
            color: BoyHomeTokens.pink,
          ),
          const SizedBox(height: BoyHomeTokens.gap),
          Text(
            appText.homeLikedEmpty,
            textAlign: TextAlign.center,
            style: Styles.quicksand14.copyWith(
              color: BoyHomeTokens.muted,
              height: 1.35,
            ),
          ),
        ],
      ),
    ),
  );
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
