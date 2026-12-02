import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/coin_order.dart';
import '../format/coin_formats.dart';

/// One coin purchase (`GET /wallet/orders`): pack, coins, price, status.
class OrderTile extends StatelessWidget {
  const OrderTile({required this.order, super.key});

  final CoinOrder order;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final (status, color) = _status(l10n, order.status);
    final at = order.paidAt ?? order.createdAt;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.receipt_long_outlined, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.packageName,
                  style: Styles.quicksand14SemiBold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.walletOrderSummary(
                    formatCoins(locale, order.coins),
                    formatMoneyMinor(locale, order.amountMinor, order.currency),
                  ),
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
                if (at != null)
                  Text(
                    formatWhen(locale, at),
                    style: Styles.quicksand10.copyWith(color: colors.textDim),
                  ),
                if (order.failureReason case final reason?)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      reason,
                      style: Styles.quicksand11.copyWith(
                        color: colors.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              status,
              textAlign: TextAlign.end,
              style: Styles.quicksand12Bold.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }

  static (String, Color) _status(
    AppText l10n,
    CoinOrderStatus status,
  ) => switch (status) {
    CoinOrderStatus.paid => (l10n.walletOrderStatusPaid, Palette.good),
    CoinOrderStatus.processing => (
      l10n.walletOrderStatusProcessing,
      Palette.gold,
    ),
    CoinOrderStatus.created => (l10n.walletOrderStatusCreated, Palette.gold),
    CoinOrderStatus.failed => (l10n.walletOrderStatusFailed, Palette.danger),
    CoinOrderStatus.expired => (l10n.walletOrderStatusExpired, Palette.danger),
    CoinOrderStatus.refunded => (l10n.walletOrderStatusRefunded, Palette.gold),
    CoinOrderStatus.partiallyRefunded => (
      l10n.walletOrderStatusPartiallyRefunded,
      Palette.gold,
    ),
    CoinOrderStatus.other => (l10n.walletOrderStatusOther, Palette.violet),
  };
}
