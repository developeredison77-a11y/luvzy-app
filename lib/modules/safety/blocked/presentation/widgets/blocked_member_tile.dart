import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/member_avatar.dart';
import '../../../domain/entities/blocked_member.dart';

/// The member's name with age, as lists show it ("Asha, 27").
String blockedMemberTitle(BlockedMember member) {
  final age = member.age;
  return age == null ? member.name : '${member.name}, $age';
}

/// One blocked member with an Unblock button.
class BlockedMemberTile extends StatelessWidget {
  const BlockedMemberTile({
    required this.member,
    required this.unblocking,
    required this.onUnblock,
    super.key,
  });

  final BlockedMember member;
  final bool unblocking;
  final VoidCallback onUnblock;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          MemberAvatar(name: member.name, photoUrl: member.photoUrl, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.safetyBlockedRow(blockedMemberTitle(member)),
                  style: Styles.quicksand14Bold,
                ),
                const SizedBox(height: 3),
                Text(
                  member.isChatOnly
                      ? l10n.safetyBlockedScopeChat
                      : l10n.safetyBlockedScopeAll,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AppOutlineButton(
            label: unblocking
                ? l10n.safetyBlockedUnblocking
                : l10n.safetyBlockedUnblock,
            onPressed: unblocking ? null : onUnblock,
          ),
        ],
      ),
    );
  }
}
