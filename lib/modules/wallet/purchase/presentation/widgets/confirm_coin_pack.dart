import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../wallet/presentation/format/coin_formats.dart';

/// Asks the member to confirm buying [package] (coins and the server's
/// price; the test wording while [testMode]). True only when confirmed.
/// Every page that sells coin packs asks with this one dialog.
Future<bool> confirmCoinPack(
  BuildContext context,
  CoinPackage package, {
  required bool testMode,
}) async {
  final l10n = appText;
  final yes = await showConfirmDialog(
    context,
    title: l10n.walletConfirmPackTitle,
    message:
        (testMode
        ? l10n.walletConfirmPackMessageTest
        : l10n.walletConfirmPackMessage)(
          formatCoins(l10n.localeName, package.totalCoins),
          formatMoneyMinor(
            l10n.localeName,
            package.priceMinor,
            package.currency,
          ),
        ),
    confirm: l10n.walletConfirmPackConfirm,
    confirmIcon: Icons.lock_rounded,
  );
  return yes == true;
}
