import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../../../shared/widgets/gradient_button.dart';
import '../../../domain/entities/coin_package.dart';
import '../format/coin_formats.dart';

/// A coin pack as the server lists it (coins, bonus and price are its).
class CoinPackCard extends StatelessWidget {
  const CoinPackCard({
    required this.package,
    required this.onBuy,
    this.busy = false,
    super.key,
  });

  final CoinPackage package;

  /// Null while purchases are unavailable or another one is running.
  final VoidCallback? onBuy;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final title = package.label ?? package.name;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.monetization_on_outlined, color: Palette.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Styles.quicksand12Bold.copyWith(color: Palette.violet),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.walletPackTotalCoins(formatCoins(locale, package.totalCoins)),
            style: Styles.quicksand20Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 2),
          Text(
            package.bonusCoins > 0
                ? l10n.walletPackCoinsWithBonus(
                    formatCoins(locale, package.coins),
                    formatCoins(locale, package.bonusCoins),
                  )
                : l10n.walletPackCallingCoins(
                    formatCoins(locale, package.coins),
                  ),
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
          const SizedBox(height: 12),
          Text(
            formatMoneyMinor(locale, package.priceMinor, package.currency),
            style: Styles.quicksand20Bold.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: 10),
          GradientButton(
            label: l10n.walletPackGetCoins,
            icon: Icons.add_card_rounded,
            busy: busy,
            onPressed: onBuy,
          ),
        ],
      ),
    );
  }
}
