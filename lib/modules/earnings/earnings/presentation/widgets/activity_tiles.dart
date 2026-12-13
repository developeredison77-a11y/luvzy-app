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

/// One withdrawal request with its server status.
class WithdrawalTile extends StatelessWidget {
  const WithdrawalTile({required this.record, super.key});

  final WithdrawalRecord record;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final method = record.bankName == null
        ? ''
        : ' · ${record.bankName} ${record.maskedAccount ?? ''}'.trimRight();
    final done = record.status == 'completed';
    final failed = record.status == 'failed';
    final rejected = record.status == 'rejected' || failed;
    final reference = record.settlementReference;
    final color = done
        ? Palette.good
        : rejected
        ? Palette.danger
        : Palette.gold;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            done
                ? Icons.check_circle_outline
                : rejected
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
                  '${formatRupees(l10n.localeName, record.amount)}$method',
                  style: Styles.quicksand14SemiBold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                if (done && reference != null && reference.isNotEmpty)
                  Text(
                    l10n.earningsWithdrawalsPaidReference(reference),
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
                  ),
                if (failed)
                  Text(
                    l10n.earningsWithdrawalsFailedNote,
                    style: Styles.quicksand11.copyWith(color: Palette.danger),
                  ),
                if (record.rejectionReason case final reason?)
                  Text(
                    reason,
                    style: Styles.quicksand11.copyWith(color: colors.textMuted),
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
