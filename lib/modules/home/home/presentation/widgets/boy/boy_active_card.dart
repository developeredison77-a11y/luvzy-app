import 'package:flutter/material.dart';

import '../../../../../../core/text/text.dart';
import '../../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../../discovery/domain/entities/active_profile.dart';

/// The size of the boy's Active Girls strip. The card's height comes from the
/// shared [ProfileCardMetrics], so it follows the width and the text scale
/// instead of being a number that a large font can outgrow.
abstract final class BoyActiveStrip {
  static const minTileWidth = 158.0;
  static const maxTileWidth = 200.0;
  static const spacing = 12.0;

  /// How many cards show across a narrow phone (the rest peeks in).
  static const _narrowVisible = 1.65;

  /// Two cards side by side across [contentWidth], within a comfortable size.
  /// When two do not fit at the minimum size, the cards are sized so that
  /// about 1.65 show and the next one peeks in on purpose.
  static double tileWidth(double contentWidth) {
    final two = (contentWidth - spacing) / 2;
    if (two >= minTileWidth) return two.clamp(minTileWidth, maxTileWidth);
    return ((contentWidth - spacing) / _narrowVisible).clamp(
      minTileWidth,
      maxTileWidth,
    );
  }

  /// Side padding of the strip: it bleeds to the screen edges and the first
  /// and last cards line up with the page.
  static const bleed = 16.0;

  /// Most buttons a card shows (video, audio, chat), so the strip leaves room
  /// for the widest card even when the buttons wrap on a narrow tile.
  static const _actionCount = 3;

  /// The strip's (and every card's) height at the current text scale.
  static double height(BuildContext context, double tileWidth) =>
      ProfileCardMetrics.height(
        context,
        width: tileWidth,
        actionCount: _actionCount,
        reserveActionRow: true,
      ).ceilToDouble();
}

/// One girl online now in the boy's Home strip, as a shared [ProfileCard]: the
/// photo (opens the profile) with the Online pill, a like heart and the name
/// with a verified badge, then round video, audio and chat buttons for what
/// she offers.
class BoyActiveCard extends StatelessWidget {
  const BoyActiveCard({
    required this.profile,
    required this.width,
    required this.likePending,
    required this.onOpenProfile,
    required this.onToggleLike,
    required this.onVideo,
    required this.onAudio,
    required this.onChat,
    super.key,
  });

  final ActiveProfile profile;
  final double width;
  final bool likePending;

  /// Null when she has no id to open.
  final VoidCallback? onOpenProfile;
  final VoidCallback onToggleLike;
  final VoidCallback onVideo;
  final VoidCallback onAudio;

  /// Null when she has no id to chat with.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final age = profile.age;
    final name = profile.name;
    final key = profile.profileKey;
    final liked = profile.liked;
    return ProfileCard(
      width: width,
      name: name,
      title: age == null ? name : '$name, $age',
      age: age,
      photoUrl: profile.photoUrl,
      verified: profile.verified,
      online: true,
      onOpen: onOpenProfile,
      reserveActionRow: true,
      favourite: ProfileCardFavourite(
        key: ValueKey('home-like-$key'),
        active: liked,
        tooltip: liked
            ? text.discoveryOnlineUnlikeLabel(name)
            : text.discoveryOnlineLikeLabel(name),
        onPressed: likePending ? null : onToggleLike,
      ),
      actions: [
        if (profile.videoEnabled)
          ProfileCardAction(
            kind: ProfileCardActionKind.video,
            key: ValueKey('home-video-$key'),
            tooltip: text.discoveryOnlineVideoCallLabel(name),
            onPressed: onVideo,
          ),
        if (profile.audioEnabled)
          ProfileCardAction(
            kind: ProfileCardActionKind.audio,
            key: ValueKey('home-audio-$key'),
            tooltip: text.discoveryOnlineAudioCallLabel(name),
            onPressed: onAudio,
          ),
        if (profile.chatEnabled)
          ProfileCardAction(
            kind: ProfileCardActionKind.chat,
            key: ValueKey('home-chat-$key'),
            tooltip: text.discoveryOnlineChatLabel(name),
            onPressed: onChat,
          ),
      ],
    );
  }
}

/// A loading placeholder with the size and layout of a [BoyActiveCard].
class BoyActiveCardSkeleton extends StatelessWidget {
  const BoyActiveCardSkeleton({required this.width, super.key});

  final double width;

  @override
  Widget build(BuildContext context) => ProfileCardSkeleton(
    width: width,
    actionCount: 3,
    reserveActionRow: true,
    onlinePill: true,
    favourite: true,
  );
}
