import 'package:flutter/material.dart';

import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/referral_summary.dart';
import '../format/referral_format.dart';

/// One invited friend: the name, the status and "Spent ₹X of ₹500" with a
/// progress bar.
class ReferralProgressTile extends StatelessWidget {
  const ReferralProgressTile({
    required this.friend,
    required this.thresholdMinor,
    super.key,
  });

  final ReferredFriend friend;
  final int thresholdMinor;

  Color _statusColor(AppColors colors) => switch (friend.status) {
    ReferralStatus.rewardEarned => Palette.good,
    ReferralStatus.underReview => Palette.gold,
    ReferralStatus.notEligible || ReferralStatus.reversed => colors.textMuted,
    ReferralStatus.inProgress => Palette.violet,
  };

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final spent = referralSpentLabel(friend.spentMinor, thresholdMinor);
    final status = referralStatusLabel(friend.status);
    final fraction = (friend.progressPercent / 100).clamp(0.0, 1.0);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Semantics(
        container: true,
        label: '${friend.name}. $status. $spent',
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    friend.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Styles.quicksand14Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  status,
                  style: Styles.quicksand12Bold.copyWith(
                    color: _statusColor(colors),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SkeletonBone(
              radius: 4,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    Container(height: 8, color: colors.surfaceHigh),
                    FractionallySizedBox(
                      widthFactor: fraction,
                      child: Container(
                        key: ValueKey('referral-bar-${friend.id}'),
                        height: 8,
                        color: Palette.violet,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              spent,
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
