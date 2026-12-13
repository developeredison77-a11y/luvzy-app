import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../../shared/widgets/profile_card/profile_card_skeleton.dart';
import '../../../../discovery/domain/entities/active_profile.dart';

/// The size of the active members strip. The tile's height comes from the
/// shared [ProfileCardMetrics], so it follows the text scale instead of being
/// a number that a large font can outgrow.
abstract final class ActiveStrip {
  static const tileWidth = 164.0;
  static const gap = 12.0;

  /// Most buttons a tile shows (video, audio, chat).
  static const _actionCount = 3;

  /// The strip's (and every tile's) height at the current text scale.
  static double height(BuildContext context) => ProfileCardMetrics.height(
    context,
    width: tileWidth,
    actionCount: _actionCount,
    reserveActionRow: true,
  ).ceilToDouble();
}

/// One member online now in the Home strip, as a shared [ProfileCard]: the
/// photo (opens the profile) with the Online pill and the name and age, then
/// the actions that suit them. A girl's card (shown to a boy) has a like
/// heart on the photo and the video, audio and chat actions she offers; a
/// boy's card (shown to a girl) has the Interest toggle and chat.
class ActiveMemberTile extends StatelessWidget {
  const ActiveMemberTile({
    required this.profile,
    required this.forGirl,
    required this.likePending,
    required this.onOpenProfile,
    required this.onToggleLike,
    required this.onVideo,
    required this.onAudio,
    required this.onChat,
    super.key,
  });

  /// The strip is shown to a girl (the cards are boys) rather than a boy.
  final bool forGirl;
  final ActiveProfile profile;
  final bool likePending;

  /// Null when the member has no id to open.
  final VoidCallback? onOpenProfile;
  final VoidCallback onToggleLike;
  final VoidCallback onVideo;
  final VoidCallback onAudio;

  /// Null when the member has no id to chat with.
  final VoidCallback? onChat;

  @override
  Widget build(BuildContext context) {
    final text = appText;
    final age = profile.age;
    final name = profile.name;
    final key = profile.profileKey;
    final liked = profile.liked;
    final interestLabel = liked
        ? text.discoveryOnlineInterested
        : text.discoveryActionInterest;
    final chat = profile.chatEnabled
        ? ProfileCardAction(
            kind: ProfileCardActionKind.chat,
            key: ValueKey('home-chat-$key'),
            tooltip: text.discoveryOnlineChatLabel(name),
            onPressed: onChat,
          )
        : null;
    return ProfileCard(
      width: ActiveStrip.tileWidth,
      name: name,
      title: age == null ? name : '$name, $age',
      age: age,
      photoUrl: profile.photoUrl,
      verified: profile.verified,
      online: true,
      onOpen: onOpenProfile,
      reserveActionRow: true,
      favourite: forGirl
          ? null
          : ProfileCardFavourite(
              key: ValueKey('home-like-$key'),
              active: liked,
              tooltip: liked
                  ? text.discoveryOnlineUnlikeLabel(name)
                  : text.discoveryOnlineLikeLabel(name),
              onPressed: likePending ? null : onToggleLike,
            ),
      actions: forGirl
          ? [
              ProfileCardAction(
                kind: ProfileCardActionKind.interest,
                key: ValueKey('home-interest-$key'),
                tooltip: interestLabel,
                label: interestLabel,
                fitLabels: [
                  text.discoveryOnlineInterested,
                  text.discoveryActionInterest,
                ],
                active: liked,
                busy: likePending,
                onPressed: likePending ? null : onToggleLike,
              ),
              if (chat != null) chat,
            ]
          : [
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
              if (chat != null) chat,
            ],
    );
  }
}

/// A loading placeholder with the same size and layout as an
/// [ActiveMemberTile].
class ActiveMemberTileSkeleton extends StatelessWidget {
  const ActiveMemberTileSkeleton({this.forGirl = false, super.key});

  /// The tile is shown to a girl (a boy's card: Online pill, interest pill
  /// and chat) rather than to a boy (a girl's card: pill, heart and the
  /// round call buttons).
  final bool forGirl;

  @override
  Widget build(BuildContext context) => ProfileCardSkeleton(
    width: ActiveStrip.tileWidth,
    actionCount: forGirl ? 2 : 3,
    interest: forGirl,
    reserveActionRow: true,
    onlinePill: true,
    favourite: !forGirl,
  );
}
