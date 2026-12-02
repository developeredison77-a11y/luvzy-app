import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/error_note.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/payout_account.dart';

/// The saved payout account (masked number only) or the prompt to add one.
class PayoutCard extends StatelessWidget {
  const PayoutCard({required this.account, required this.onEdit, super.key});

  final PayoutAccount? account;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final account = this.account;
    if (account == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StateNote(
            icon: Icons.account_balance_outlined,
            title: l10n.earningsPayoutEmptyTitle,
            message: l10n.earningsPayoutEmptyMessage,
          ),
          const SizedBox(height: 8),
          AppOutlineButton(
            label: l10n.earningsPayoutAdd,
            icon: Icons.add,
            onPressed: onEdit,
          ),
        ],
      );
    }
    final (status, color) = payoutStatus(l10n, account);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.account_balance_outlined, color: Palette.violet),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${account.bankName} ${account.maskedNumber}',
                      style: Styles.quicksand14Bold.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    Text(
                      '${account.holderName} · ${account.ifsc}',
                      style: Styles.quicksand12.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  status,
                  textAlign: TextAlign.end,
                  style: Styles.quicksand11Bold.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        AppOutlineButton(
          label: l10n.earningsPayoutUpdate,
          icon: Icons.edit_outlined,
          onPressed: onEdit,
        ),
      ],
    );
  }

  /// The verification label and its color.
  static (String, Color) payoutStatus(AppText l10n, PayoutAccount account) =>
      switch (account.verificationStatus) {
        'verified' => (l10n.earningsPayoutVerified, Palette.good),
        'rejected' => (l10n.earningsPayoutRejected, Palette.danger),
        _ => (l10n.earningsPayoutPending, Palette.gold),
      };
}
