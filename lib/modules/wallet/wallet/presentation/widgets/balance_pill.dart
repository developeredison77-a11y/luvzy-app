import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/glass.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../format/coin_formats.dart';

/// The member's coin balance as a small pill, exactly as the server reports it.
class BalancePill extends StatelessWidget {
  const BalancePill({required this.balance, super.key});

  /// Null while the balance is not known.
  final int? balance;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final value = balance == null
        ? '—'
        : formatCoins(l10n.localeName, balance ?? 0);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Semantics(
        container: true,
        label: '${l10n.walletBalanceLabel}: $value',
        child: ExcludeSemantics(
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
            decoration: BoxDecoration(
              color: Glass.pillFill,
              borderRadius: BorderRadius.circular(Glass.pillRadius),
              border: Border.all(color: Glass.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.monetization_on_rounded,
                  color: Palette.gold,
                  size: 22,
                ),
                const SizedBox(width: 6),
                Text(
                  value,
                  style: Styles.quicksand16Bold.copyWith(
                    color: AppColors.of(context).textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
