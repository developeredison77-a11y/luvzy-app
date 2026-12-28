import 'package:flutter/material.dart';

import '../../../../../core/text/formats.dart';
import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/chat_conversation.dart';
import '../../../thread/presentation/widgets/message_bubble.dart';

/// One row of the conversations list: avatar, name, last message (with
/// WhatsApp style ticks when it is the viewer's own), time and the unread
/// badge.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    required this.conversation,
    required this.onTap,
    super.key,
  });

  final ChatConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final participant = conversation.participant;
    final latest = conversation.latestMessage;
    final unread = conversation.unreadCount;
    final name = participant.deleted
        ? l10n.chatDeletedMember
        : participant.name.isEmpty
        ? l10n.chatThreadConversation
        : participant.name;
    final preview = latest == null
        ? l10n.chatEmptySayHello
        : latest.removed
        ? l10n.chatMessageRemoved
        : latest.mine
        ? l10n.chatListLatestMine(latest.body)
        : latest.body;
    return Semantics(
      container: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            MemberAvatar(
              name: name,
              photoUrl: participant.deleted ? null : participant.photoUrl,
              size: 50,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand15Bold,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (latest != null && latest.mine) ...[
                        MessageTicks(
                          status: messageStatusOf(
                            latest,
                            readThroughId: conversation.readThroughId,
                            deliveredThroughId: conversation.deliveredThroughId,
                          ),
                          color: colors.textMuted,
                          size: 15,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: unread > 0
                              ? Styles.quicksand12Bold.copyWith(
                                  color: colors.textPrimary,
                                )
                              : Styles.quicksand12.copyWith(
                                  color: colors.textMuted,
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (latest != null)
                  Text(
                    _time(l10n.localeName, latest.createdAt),
                    style: Styles.quicksand11.copyWith(color: colors.textDim),
                  ),
                if (unread > 0) ...[
                  const SizedBox(height: 4),
                  Semantics(
                    label: l10n.chatListUnread(unread),
                    excludeSemantics: true,
                    child: SkeletonBone(
                      radius: 11,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 22),
                        height: 22,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: Palette.gradient,
                          borderRadius: const BorderRadius.all(
                            Radius.circular(11),
                          ),
                          boxShadow: inPageSkeleton(context)
                              ? null
                              : Glass.glow(alpha: .45, blur: 10),
                        ),
                        child: Text(
                          unread > 99 ? '99+' : '$unread',
                          style: Styles.quicksand11Bold.copyWith(
                            color: Palette.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// The time for today's messages, the date for older ones.
  static String _time(String locale, DateTime at) {
    final now = DateTime.now();
    final sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    return sameDay
        ? jmFormat(locale).format(at)
        : mmmdFormat(locale).format(at);
  }
}
