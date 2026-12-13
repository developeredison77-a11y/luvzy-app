import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/widgets/glass/glass_card.dart';
import '../format/coin_formats.dart';

/// The member's coin balance, exactly as the server reports it.
class BalanceCard extends StatelessWidget {
  const BalanceCard({required this.balance, super.key});

  /// Null while the balance is not known.
  final int? balance;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final value = balance == null
        ? '—'
        : formatCoins(l10n.localeName, balance ?? 0);
    return Semantics(
      container: true,
      label: '${l10n.walletBalanceLabel}: $value',
      child: ExcludeSemantics(
        child: GlassCard(
          glow: true,
          borderColor: Glass.borderStrong,
          gradient: Glass.heroFill,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.walletBalanceLabel,
                style: Styles.quicksand11Bold.copyWith(color: Palette.eyebrow),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  const Icon(
                    Icons.monetization_on_rounded,
                    color: Palette.gold,
                    size: 30,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      value,
                      style: Styles.quicksand32Bold.copyWith(
                        color: Palette.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.walletBalanceNote,
                style: Styles.quicksand12.copyWith(
                  color: AppColors.of(context).textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
