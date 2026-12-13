import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/profile_card/profile_card.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_title.dart';

/// A member card on Explore and Online now: a [ProfileCard] whose photo opens
/// the profile, with the actions that suit them. A girl can be liked (heart on
/// the photo) and called; a boy can be shown interest. Both can be messaged.
class OnlineCard extends StatelessWidget {
  const OnlineCard({
    required this.member,
    required this.busy,
    required this.onOpen,
    required this.onToggleInterest,
    this.online = true,
    super.key,
  });

  final MemberProfile member;

  /// The like / interest request is in flight.
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onToggleInterest;

  /// Shows the Online badge. Everyone on the Online now page is online;
  /// Explore passes the member's own presence.
  final bool online;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final title = memberTitle(l10n, member.name, member.age);
    final interested =
        (member.liked ?? false) || (member.interestSent ?? false);
    final girl = member.isGirl;
    return ProfileCard(
      name: member.name,
      title: title,
      age: member.age,
      displayName: memberTitle(l10n, member.name, null),
      photoUrl: member.photoUrl,
      verified: member.verified,
      online: online,
      onOpen: onOpen,
      favourite: girl
          ? ProfileCardFavourite(
              key: ValueKey('online-like-${member.id}'),
              active: interested,
              tooltip: interested
                  ? l10n.discoveryOnlineUnlikeLabel(member.name)
                  : l10n.discoveryOnlineLikeLabel(member.name),
              onPressed: busy ? null : onToggleInterest,
            )
          : null,
      actions: [
        if (girl) ...[
          if (member.canVideo)
            ProfileCardAction(
              kind: ProfileCardActionKind.video,
              key: ValueKey('online-video-${member.id}'),
              tooltip: l10n.discoveryOnlineVideoCallLabel(member.name),
              onPressed: () => callMember(context, member, CallType.video),
            ),
          if (member.canAudio)
            ProfileCardAction(
              kind: ProfileCardActionKind.audio,
              key: ValueKey('online-audio-${member.id}'),
              tooltip: l10n.discoveryOnlineAudioCallLabel(member.name),
              onPressed: () => callMember(context, member, CallType.audio),
            ),
        ] else
          ProfileCardAction(
            kind: ProfileCardActionKind.interest,
            key: ValueKey('online-interest-${member.id}'),
            tooltip: interested
                ? l10n.discoveryOnlineInterested
                : l10n.discoveryActionInterest,
            label: interested
                ? l10n.discoveryOnlineInterested
                : l10n.discoveryActionInterest,
            fitLabels: [
              l10n.discoveryOnlineInterested,
              l10n.discoveryActionInterest,
            ],
            active: interested,
            busy: busy,
            onPressed: onToggleInterest,
          ),
        if (member.canChat)
          ProfileCardAction(
            kind: ProfileCardActionKind.chat,
            key: ValueKey('online-chat-${member.id}'),
            tooltip: l10n.discoveryOnlineChatLabel(member.name),
            onPressed: () => openChatWith(context, member),
          ),
      ],
    );
  }
}
