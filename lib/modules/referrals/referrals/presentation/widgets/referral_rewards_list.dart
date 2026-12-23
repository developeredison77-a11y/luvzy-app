import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/referral_summary.dart';
import '../format/referral_format.dart';

/// The reward lines: who, how many coins, and where each reward stands.
class ReferralRewardsList extends StatelessWidget {
  const ReferralRewardsList({required this.rewards, super.key});

  final List<ReferralRewardEntry> rewards;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(
              l10n.referralsRewardsHeading,
              style: Styles.quicksand17Bold.copyWith(color: colors.textPrimary),
            ),
          ),
        ),
        for (final reward in rewards)
          Padding(
            key: ValueKey('referral-reward-${reward.id}'),
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.all(14),
              child: Semantics(
                container: true,
                label:
                    '${reward.name}. ${l10n.referralsRewardCoins(reward.coins)}. '
                    '${referralRewardStatusLabel(reward.status)}'
                    '${reward.status == 'voided' ? '. ${l10n.referralsRewardNotApprovedNote}' : ''}',
                excludeSemantics: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            reward.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Styles.quicksand14Bold.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            referralRewardStatusLabel(reward.status),
                            style: Styles.quicksand12.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                          // Rejected by our team: generic, no reason shown.
                          if (reward.status == 'voided') ...[
                            const SizedBox(height: 2),
                            Text(
                              l10n.referralsRewardNotApprovedNote,
                              style: Styles.quicksand12.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.referralsRewardCoins(reward.coins),
                      style: Styles.quicksand14Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
