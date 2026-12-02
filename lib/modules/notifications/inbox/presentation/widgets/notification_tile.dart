import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/app_notification.dart';

/// One notification: who or what it is about, the server's title and
/// message as received, when it arrived, and an unread dot.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    required this.notification,
    required this.onTap,
    super.key,
  });

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final person = notification.person;
    final created = notification.createdAt;
    final unread = notification.isUnread;
    return Semantics(
      button: unread,
      label: unread ? l10n.notificationsUnreadLabel : null,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (person != null)
                MemberAvatar(
                  name: person.name,
                  photoUrl: person.photoUrl,
                  size: 40,
                )
              else
                CircleAvatar(
                  radius: 20,
                  backgroundColor: colors.surfaceHigh,
                  child: Icon(
                    _icon(notification.category),
                    color: Palette.violet,
                  ),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notification.title, style: Styles.quicksand14Bold),
                    if (notification.message.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notification.message,
                        style: Styles.quicksand12.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                    if (created != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        DateFormat.yMMMd(
                          l10n.localeName,
                        ).add_jm().format(created.toLocal()),
                        style: Styles.quicksand10.copyWith(
                          color: colors.textDim,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (unread)
                const Padding(
                  padding: EdgeInsets.only(left: 8, top: 4),
                  child: CircleAvatar(
                    radius: 4,
                    backgroundColor: Palette.violet,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _icon(NotificationCategory? category) => switch (category) {
    NotificationCategory.matches => Icons.favorite_border_rounded,
    NotificationCategory.chats => Icons.chat_bubble_outline_rounded,
    NotificationCategory.calls => Icons.call_outlined,
    _ => Icons.notifications_none_rounded,
  };
}
