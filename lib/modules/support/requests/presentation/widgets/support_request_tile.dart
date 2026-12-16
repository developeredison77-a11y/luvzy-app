import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/support_request.dart';
import 'support_labels.dart';

/// One contact request in the list.
class SupportRequestTile extends StatelessWidget {
  const SupportRequestTile({
    required this.request,
    required this.onTap,
    super.key,
  });

  final SupportRequestSummary request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final topic = request.topic;
    final (status, color) = supportStatusLabel(
      l10n,
      resolved: request.isResolved,
      replied: request.replied,
    );
    final last = request.lastMessage;
    return Semantics(
      button: true,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              topic == null
                  ? Icons.support_agent_rounded
                  : supportTopicIcon(topic),
              color: Palette.violet,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(request.subject, style: Styles.quicksand14Bold),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SupportStatusPill(label: status, color: color),
                      if (topic != null)
                        Text(
                          supportTopicLabel(l10n, topic),
                          style: Styles.quicksand11.copyWith(
                            color: colors.textDim,
                          ),
                        ),
                      Text(
                        request.reference,
                        style: Styles.quicksand11.copyWith(
                          color: colors.textDim,
                        ),
                      ),
                    ],
                  ),
                  if (last != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      last,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Styles.quicksand12.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    supportTime(
                      l10n,
                      request.lastMessageAt ?? request.createdAt,
                    ),
                    style: Styles.quicksand10.copyWith(color: colors.textDim),
                  ),
                ],
              ),
            ),
            if (request.unreadCount > 0)
              Semantics(
                label: l10n.supportUnreadReplies(request.unreadCount),
                excludeSemantics: true,
                child: SkeletonBone(
                  child: CircleAvatar(
                    radius: 11,
                    backgroundColor: Palette.pink,
                    child: Text(
                      '${request.unreadCount}',
                      style: Styles.quicksand11Bold.copyWith(
                        color: Palette.white,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
