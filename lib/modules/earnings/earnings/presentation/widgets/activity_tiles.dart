import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/withdrawal.dart';
import '../format/rupee_format.dart';

/// One earning of the host.
class EarningsTransactionTile extends StatelessWidget {
  const EarningsTransactionTile({required this.item, super.key});

  final EarningsTransaction item;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final (title, icon) = switch (item.type) {
      'video' => (l10n.earningsActivityTypeVideo, Icons.videocam_outlined),
      'audio' => (l10n.earningsActivityTypeAudio, Icons.call_outlined),
      'call' => (l10n.earningsActivityTypeCall, Icons.videocam_outlined),
      'chat' => (l10n.earningsActivityTypeChat, Icons.chat_bubble_outline),
      'gift' => (l10n.earningsActivityTypeGift, Icons.card_giftcard),
      _ => (l10n.earningsActivityTypeAdjustment, Icons.tune),
    };
    final date = item.date;
    final earned = item.earnedPaise;
    final reduced = item.reducedPaise ?? 0;
    final callMinutes = item.minutes;
    final seconds = item.durationSeconds;
    final span = seconds != null
        ? '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}'
        : l10n.earningsActivityCallMinutes(callMinutes ?? 0);
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 17,
            backgroundColor: colors.surfaceHigh,
            child: Icon(icon, size: 17, color: Palette.violet),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Styles.quicksand14Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (date != null)
                  Text(
                    formatDay(locale, date),
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                if (callMinutes != null && earned != null)
                  Text(
                    l10n.earningsActivityCallDetails(
                      span,
                      formatRupees(locale, earned / 100),
                    ),
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                if (callMinutes != null && reduced > 0)
                  Text(
                    l10n.earningsActivityShortCallReduction(
                      formatRupees(locale, reduced / 100),
                    ),
                    style: Styles.quicksand11.copyWith(color: Palette.danger),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${item.isCredit ? '+' : ''}${formatRupees(locale, item.amountPaise / 100)}',
            style: Styles.quicksand14Bold.copyWith(
              color: item.isCredit ? Palette.good : Palette.danger,
            ),
          ),
        ],
      ),
    );
  }
}

/// One withdrawal request with its server status, its requested date and a
/// line that says what the status means. A pending request can be cancelled
/// while [record] says so.
class WithdrawalTile extends StatelessWidget {
  const WithdrawalTile({
    required this.record,
    this.onCancel,
    this.cancelling = false,
    super.key,
  });

  final WithdrawalRecord record;

  /// Asks to cancel this request; no cancel button without it.
  final VoidCallback? onCancel;

  /// A cancel request for this row is on its way.
  final bool cancelling;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final method = record.bankName == null
        ? ''
        : ' · ${record.bankName} ${record.maskedAccount ?? ''}'.trimRight();
    final done = record.status == 'completed';
    final cancelled = record.status == 'cancelled';
    final rejected = record.status == 'rejected' || record.status == 'failed';
    final color = done
        ? Palette.good
        : rejected
        ? Palette.danger
        : cancelled
        ? colors.textMuted
        : Palette.gold;
    final requestedAt = record.requestedAt;
    final info = _info(l10n);
    final canCancel =
        record.status == 'pending' && record.canCancel && onCancel != null;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done
                ? Icons.check_circle_outline
                : rejected || cancelled
                ? Icons.cancel_outlined
                : Icons.hourglass_top,
            color: color,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${formatRupees(locale, record.amount)}$method',
                  style: Styles.quicksand14SemiBold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                // A released request pays nothing out, so no "You receive".
                if (record.feeApplied && !cancelled && !rejected)
                  Text(
                    l10n.earningsWithdrawalsFeeLine(
                      formatRupees(locale, record.serviceFeeAmount),
                      formatRupees(locale, record.netAmount),
                    ),
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                if (requestedAt != null)
                  Text(
                    l10n.earningsWithdrawalsRequestedOn(
                      formatDay(locale, requestedAt),
                    ),
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                if (info != null)
                  Text(
                    info,
                    style: Styles.quicksand11.copyWith(
                      color: rejected ? Palette.danger : colors.textMuted,
                    ),
                  ),
                if (canCancel)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      key: ValueKey('withdrawal-cancel-${record.id}'),
                      onPressed: cancelling ? null : onCancel,
                      child: Text(l10n.earningsWithdrawalsCancelAction),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              withdrawalStatusLabel(l10n, record.status),
              textAlign: TextAlign.end,
              style: Styles.quicksand11Bold.copyWith(color: colors.textMuted),
            ),
          ),
        ],
      ),
    );
  }

  /// What the status means for the host; null for a status this app does
  /// not know.
  String? _info(AppText l10n) {
    final locale = l10n.localeName;
    final reference = record.settlementReference;
    final message = record.hostMessage;
    final paidAt = record.completedAt;
    final suggested = record.suggestedPayoutAt;
    final cancelledAt = record.cancelledAt;
    return switch (record.status) {
      'pending' =>
        suggested == null
            ? l10n.earningsWithdrawalsPendingNote
            : l10n.earningsWithdrawalsPendingNoteBy(
                formatDay(locale, suggested),
              ),
      'approved' =>
        suggested == null
            ? l10n.earningsWithdrawalsApprovedNote
            : l10n.earningsWithdrawalsApprovedNoteBy(
                formatDay(locale, suggested),
              ),
      'completed' =>
        paidAt != null
            ? (reference != null && reference.isNotEmpty
                  ? l10n.earningsWithdrawalsPaidOn(
                      formatDay(locale, paidAt),
                      reference,
                    )
                  : l10n.earningsWithdrawalsPaidOnDate(
                      formatDay(locale, paidAt),
                    ))
            : reference != null && reference.isNotEmpty
            ? l10n.earningsWithdrawalsPaidReference(reference)
            : null,
      'rejected' =>
        message != null && message.isNotEmpty
            ? message
            : l10n.earningsWithdrawalsReturnedNote,
      'failed' =>
        message != null && message.isNotEmpty
            ? message
            : l10n.earningsWithdrawalsFailedNote,
      'cancelled' =>
        cancelledAt != null
            ? l10n.earningsWithdrawalsCancelledOn(
                formatDay(locale, cancelledAt),
              )
            : l10n.earningsWithdrawalsCancelledNote,
      _ => null,
    };
  }

  /// A known status in the member's language; a status this app version
  /// does not know is shown as the server sent it.
  static String withdrawalStatusLabel(AppText l10n, String status) =>
      switch (status) {
        'pending' => l10n.earningsWithdrawalsStatusPending,
        'processing' => l10n.earningsWithdrawalsStatusProcessing,
        'approved' => l10n.earningsWithdrawalsStatusApproved,
        'completed' => l10n.earningsWithdrawalsStatusCompleted,
        'rejected' => l10n.earningsWithdrawalsStatusRejected,
        'failed' => l10n.earningsWithdrawalsStatusFailed,
        'cancelled' => l10n.earningsWithdrawalsStatusCancelled,
        _ => _raw(status),
      };

  static String _raw(String status) {
    final text = status.replaceAll('_', ' ');
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }
}
