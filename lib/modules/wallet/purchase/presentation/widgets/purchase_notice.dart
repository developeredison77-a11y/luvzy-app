import '../../../../../core/text/text.dart';
import '../../../../../shared/widgets/app_toast.dart';
import '../../../wallet/presentation/format/coin_formats.dart';
import '../../../domain/entities/play_order.dart';
import '../../../domain/repositories/wallet_repository.dart';
import '../bloc/purchase_state.dart';

/// A toast for a finished purchase, or null while it is idle or running.
class PurchaseNotice {
  const PurchaseNotice(this.text, this.type);

  final String text;
  final AppToastType type;
}

PurchaseNotice? purchaseNotice(
  AppText l10n,
  PurchaseState state,
) => switch (state) {
  PurchaseIdle() || PurchaseInProgress() => null,
  PurchaseSucceeded(:final coinsAdded) => PurchaseNotice(
    l10n.walletPurchaseCoinsAdded(formatCoins(l10n.localeName, coinsAdded)),
    AppToastType.success,
  ),
  PurchasePending() => PurchaseNotice(
    l10n.walletPurchasePending,
    AppToastType.info,
  ),
  PurchaseRecovering() => PurchaseNotice(
    l10n.walletPurchaseRecovering,
    AppToastType.info,
  ),
  PurchaseCancelled() => PurchaseNotice(
    l10n.walletPurchaseCancelled,
    AppToastType.info,
  ),
  PurchaseUnavailable(:final reason, :final failure) => PurchaseNotice(
    reason == PurchaseUnavailableReason.notInApp || failure == null
        ? l10n.walletPurchasesNotInAppMessage
        : l10n.failureMessage(failure),
    reason == PurchaseUnavailableReason.notInApp
        ? AppToastType.info
        : AppToastType.error,
  ),
  PurchaseFailed(:final reason, :final message, :final failure) =>
    PurchaseNotice(switch (reason) {
      PurchaseFailureReason.requestFailed =>
        failure == null
            ? l10n.walletPurchaseFailed
            : l10n.failureMessage(failure),
      PurchaseFailureReason.confirmFailed => l10n.walletPurchaseNotConfirmed,
      PurchaseFailureReason.declined => message ?? l10n.walletPurchaseFailed,
      PurchaseFailureReason.notCompleted =>
        message ?? l10n.walletPurchaseNotCompleted,
      PurchaseFailureReason.walletUnsupported =>
        l10n.walletPurchaseWalletUnsupported,
      PurchaseFailureReason.checkoutUnavailable =>
        l10n.walletPurchaseCheckoutFailed,
      PurchaseFailureReason.playRejected => switch (failure) {
        PlayPurchaseRejectedFailure(:final rejection) => switch (rejection) {
          PlayPurchaseRejection.purchaseCancelled =>
            l10n.walletPurchasePlayCancelled,
          PlayPurchaseRejection.testPurchaseRefused =>
            l10n.walletPurchasePlayTestRefused,
          PlayPurchaseRejection.orderClosed =>
            l10n.walletPurchasePlayOrderClosed,
          PlayPurchaseRejection.livePurchaseRefused =>
            l10n.walletPurchasePlayLiveRefused,
          _ => l10n.walletPurchasePlayRejected,
        },
        _ => l10n.walletPurchasePlayRejected,
      },
    }, AppToastType.error),
};
