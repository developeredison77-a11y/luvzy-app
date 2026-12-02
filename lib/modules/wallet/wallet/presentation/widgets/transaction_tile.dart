import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/wallet_transaction.dart';
import '../format/coin_formats.dart';

/// One line of the coin ledger.
class TransactionTile extends StatelessWidget {
  const TransactionTile({required this.entry, super.key});

  final WalletTransaction entry;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final color = entry.isCredit ? Palette.good : Palette.danger;
    final at = entry.createdAt;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            entry.isCredit
                ? Icons.add_circle_outline
                : Icons.remove_circle_outline,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.description,
                  style: Styles.quicksand14SemiBold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.walletHistoryBalanceAfter(
                    formatCoins(locale, entry.balanceAfter),
                  ),
                  style: Styles.quicksand11.copyWith(color: colors.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${entry.isCredit ? '+' : '-'}${formatCoins(locale, entry.coins)}',
                style: Styles.quicksand14Bold.copyWith(color: color),
              ),
              if (at != null)
                Text(
                  formatWhen(locale, at),
                  style: Styles.quicksand10.copyWith(color: colors.textDim),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
