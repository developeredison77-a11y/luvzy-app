import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../../../shared/widgets/confirm_dialog.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/play_checkout.dart';
import '../../../wallet/presentation/format/coin_formats.dart';

/// Asks the member to confirm buying [package]. True only when confirmed.
/// Every page that sells coin packs asks with this one dialog.
///
/// Razorpay ([play] is null): the server's price, with the test wording while
/// [testMode]. Google Play: Play's own price; without one there is no dialog
/// (an error toast instead) and the answer is false.
Future<bool> confirmCoinPack(
  BuildContext context,
  CoinPackage package, {
  required bool testMode,
  PlayCheckout? play,
}) async {
  final l10n = appText;
  final coins = formatCoins(l10n.localeName, package.totalCoins);
  final String message;
  if (play != null) {
    final price = play.priceOf(package);
    if (price == null) {
      AppToast.show(
        context,
        l10n.walletPlayPriceUnavailable,
        type: AppToastType.error,
      );
      return false;
    }
    message = l10n.walletConfirmPackMessagePlay(coins, price);
  } else {
    message =
        (testMode
        ? l10n.walletConfirmPackMessageTest
        : l10n.walletConfirmPackMessage)(
          coins,
          formatMoneyMinor(
            l10n.localeName,
            package.priceMinor,
            package.currency,
          ),
        );
  }
  final yes = await showConfirmDialog(
    context,
    title: l10n.walletConfirmPackTitle,
    message: message,
    confirm: l10n.walletConfirmPackConfirm,
    confirmIcon: Icons.lock_rounded,
  );
  return yes == true;
}
