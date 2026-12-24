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
    final reserved = overview.reservedWithdrawals;
    final hasReserved = (double.tryParse(reserved ?? '') ?? 0) > 0;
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
            key: const ValueKey('earnings-total-withdrawn'),
            l10n.earningsBalanceTotals(
              formatRupees(locale, overview.lifetimeEarnings),
              formatRupees(locale, overview.totalWithdrawn),
            ),
            style: Styles.quicksand12.copyWith(color: muted),
          ),
          if (reserved != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                l10n.earningsBalanceReserved(formatRupees(locale, reserved)),
                key: const ValueKey('earnings-reserved'),
                style: Styles.quicksand12.copyWith(color: muted),
              ),
            ),
          if (hasReserved)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                l10n.earningsBalanceReservedNote,
                key: const ValueKey('earnings-reserved-note'),
                style: Styles.quicksand11.copyWith(color: muted),
              ),
            ),
          PendingEarningsNote(
            pending: overview.pendingEarnings ?? eligibility.pendingBalance,
            nextReleaseAt:
                overview.pendingNextReleaseAt ??
                eligibility.pendingNextReleaseAt,
            color: muted,
          ),
          if ((double.tryParse(eligibility.referralReviewBalance ?? '') ?? 0) >
              0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                l10n.earningsUnderReview(
                  formatRupees(locale, eligibility.referralReviewBalance),
                ),
                key: const ValueKey('referral-review-earnings'),
                style: Styles.quicksand12.copyWith(color: muted),
              ),
            ),
          _MinimumProgress(
            minimum: overview.minimumWithdrawal ?? eligibility.minimum,
            withdrawable:
                overview.withdrawableBalance ?? eligibility.withdrawable,
            canRequest: canRequest,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.earningsBalanceStillNeeded,
                    style: Styles.quicksand12.copyWith(color: muted),
                  ),
                  Text(
                    eligibility.blockingReasons.join(' · '),
                    style: Styles.quicksand12.copyWith(color: muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The minimum withdrawal with a friendly progress bar toward it. Hidden when
/// the server sends no minimum (or 0) or no balance. Display only: the server
/// decides eligibility.
class _MinimumProgress extends StatelessWidget {
  const _MinimumProgress({
    required this.minimum,
    required this.withdrawable,
    required this.canRequest,
    required this.color,
  });

  final String? minimum;
  final String? withdrawable;

  /// Whether she can request now (all checks pass, not only the minimum).
  final bool canRequest;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final min = double.tryParse(minimum ?? '');
    final balance = double.tryParse(withdrawable ?? '');
    if (min == null || min <= 0 || balance == null) {
      return const SizedBox.shrink();
    }
    final l10n = appText;
    final locale = l10n.localeName;
    final reached = balance >= min;
    // Whole paise, so float error never shows one paisa too many.
    final remaining = ((min * 100).round() - (balance * 100).round()) / 100;
    final fraction = (balance / min).clamp(0.0, 1.0);
    return Padding(
      key: const ValueKey('earnings-minimum-progress'),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.earningsMinimumLabel(formatRupees(locale, min)),
            style: Styles.quicksand12.copyWith(
              color: Palette.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const ValueKey('earnings-minimum-bar'),
              value: fraction,
              minHeight: 8,
              backgroundColor: Palette.surface3,
              valueColor: AlwaysStoppedAnimation<Color>(
                reached ? Palette.good : Palette.violet,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            reached
                ? (canRequest
                      ? l10n.earningsMinimumReached
                      : l10n.earningsMinimumReachedOnly)
                : l10n.earningsMinimumMore(formatRupees(locale, remaining)),
            key: const ValueKey('earnings-minimum-text'),
            style: Styles.quicksand11.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}
