import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../calls/domain/entities/call_record.dart';
import '../../../domain/entities/member_profile.dart';
import '../../../presentation/widgets/member_actions.dart';
import '../../../presentation/widgets/member_title.dart';

/// A member on the Online now page: photo with an Online badge (opens the
/// profile), name, age and verified mark, then the actions that suit them.
/// A girl can be liked and called; a boy can be shown interest. Both can be
/// messaged.
class OnlineCard extends StatelessWidget {
  const OnlineCard({
    required this.member,
    required this.busy,
    required this.onOpen,
    required this.onToggleInterest,
    super.key,
  });

  final MemberProfile member;

  /// The like / interest request is in flight.
  final bool busy;
  final VoidCallback onOpen;
  final VoidCallback onToggleInterest;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final title = memberTitle(l10n, member.name, member.age);
    final interested =
        (member.liked ?? false) || (member.interestSent ?? false);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.fieldBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              button: true,
              label: l10n.discoveryExploreOpenProfile(title),
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onOpen,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MemberPhoto(name: member.name, photoUrl: member.photoUrl),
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
                                  l10n.discoveryOnlineBadge,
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
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Styles.quicksand14Bold.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      if (member.verified) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: Palette.violet,
                          semanticLabel: l10n.discoveryOnlineVerified,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (member.isGirl) ...[
                        _IconAction(
                          key: ValueKey('online-like-${member.id}'),
                          icon: interested
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: interested ? Palette.pink : null,
                          label: interested
                              ? l10n.discoveryOnlineUnlikeLabel(member.name)
                              : l10n.discoveryOnlineLikeLabel(member.name),
                          onPressed: busy ? null : onToggleInterest,
                        ),
                        if (member.canVideo)
                          _IconAction(
                            key: ValueKey('online-video-${member.id}'),
                            icon: Icons.videocam_rounded,
                            label: l10n.discoveryOnlineVideoCallLabel(
                              member.name,
                            ),
                            onPressed: () =>
                                callMember(context, member, CallType.video),
                          ),
                        if (member.canAudio)
                          _IconAction(
                            key: ValueKey('online-audio-${member.id}'),
                            icon: Icons.call_rounded,
                            label: l10n.discoveryOnlineAudioCallLabel(
                              member.name,
                            ),
                            onPressed: () =>
                                callMember(context, member, CallType.audio),
                          ),
                      ] else
                        AppOutlineButton(
                          key: ValueKey('online-interest-${member.id}'),
                          busy: busy,
                          onPressed: onToggleInterest,
                          label: interested
                              ? l10n.discoveryOnlineInterested
                              : l10n.discoveryActionInterest,
                        ),
                      if (member.canChat)
                        _IconAction(
                          key: ValueKey('online-chat-${member.id}'),
                          icon: Icons.chat_bubble_outline_rounded,
                          label: l10n.discoveryOnlineChatLabel(member.name),
                          onPressed: () => openChatWith(context, member),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    icon: Icon(icon, color: color),
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    padding: EdgeInsets.zero,
  );
}
