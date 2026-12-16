import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../../../shared/widgets/page_skeleton.dart';
import '../../../domain/entities/earnings_overview.dart';
import '../../../domain/entities/withdrawal.dart';
import '../format/rupee_format.dart';
import 'pending_earnings_note.dart';

/// The withdrawable balance with the withdraw button. Whether she may
/// withdraw, and what blocks her, is the server's answer.
class EarningsBalanceCard extends StatelessWidget {
  const EarningsBalanceCard({
    required this.overview,
    required this.eligibility,
    required this.canRequest,
    required this.onWithdraw,
    super.key,
  });

  final EarningsOverview overview;
  final WithdrawalEligibility eligibility;

  /// A payout account exists and the server says she is eligible.
  final bool canRequest;
  final VoidCallback onWithdraw;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final locale = l10n.localeName;
    final muted = AppColors.of(context).textMuted;
    return GlassCard(
      glow: !inPageSkeleton(context),
      borderColor: Glass.borderStrong,
      gradient: Glass.heroFill,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.earningsBalanceLabel,
            style: Styles.quicksand11Bold.copyWith(color: Palette.eyebrow),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              formatRupees(locale, overview.withdrawableBalance),
              style: Styles.quicksand32Bold.copyWith(color: Palette.white),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.earningsBalanceTotals(
              formatRupees(locale, overview.lifetimeEarnings),
              formatRupees(locale, overview.totalWithdrawn),
            ),
            style: Styles.quicksand12.copyWith(color: muted),
          ),
          PendingEarningsNote(
            pending: overview.pendingEarnings ?? eligibility.pendingBalance,
            nextReleaseAt:
                overview.pendingNextReleaseAt ??
                eligibility.pendingNextReleaseAt,
            holdDays: overview.earningsHoldDays ?? eligibility.earningsHoldDays,
            color: muted,
          ),
          const SizedBox(height: 12),
          GradientButton(
            label: l10n.earningsBalanceRequestWithdrawal,
            icon: Icons.account_balance_outlined,
            onPressed: canRequest ? onWithdraw : null,
          ),
          if (!eligibility.eligible && eligibility.blockingReasons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                eligibility.blockingReasons.join(' · '),
                style: Styles.quicksand12.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
  }
}
