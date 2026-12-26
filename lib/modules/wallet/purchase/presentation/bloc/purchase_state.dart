import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/services/alternative_billing.dart';

enum PurchasePhase { creatingOrder, awaitingCheckout, verifying, processing }

enum PurchaseFailureReason {
  /// The server refused a request (the [Failure] has its message).
  requestFailed,

  /// The payment could not be confirmed.
  confirmFailed,

  /// Checkout reported a failed payment (its message, when it sent one).
  declined,

  /// The server marked the order failed or expired.
  notCompleted,

  /// An external wallet was chosen, which LUVZY does not support.
  walletUnsupported,

  /// Checkout could not be opened.
  checkoutUnavailable,

  /// The server refused the Google Play purchase (the [Failure] is a
  /// `PlayPurchaseRejectedFailure` carrying the reason).
  playRejected,
}

enum PurchaseUnavailableReason {
  /// Purchases are off in this build or for this platform.
  notInApp,

  /// The server refused or is unavailable; the [Failure] has its message.
  server,
}

sealed class PurchaseState extends Equatable {
  const PurchaseState();

  @override
  List<Object?> get props => [];
}

final class PurchaseIdle extends PurchaseState {
  const PurchaseIdle();
}

/// A purchase is running; the pack buttons stay disabled.
final class PurchaseInProgress extends PurchaseState {
  const PurchaseInProgress(this.phase);

  final PurchasePhase phase;

  @override
  List<Object?> get props => [phase];
}

final class PurchaseSucceeded extends PurchaseState {
  const PurchaseSucceeded({required this.coinsAdded, this.balance});

  final int coinsAdded;

  /// The server's new balance when verify answered with one.
  final int? balance;

  @override
  List<Object?> get props => [coinsAdded, balance];
}

/// The payment is still being confirmed; coins arrive on their own.
final class PurchasePending extends PurchaseState {
  const PurchasePending();
}

final class PurchaseFailed extends PurchaseState {
  const PurchaseFailed(this.reason, {this.message, this.failure});

  final PurchaseFailureReason reason;

  /// A text from Razorpay or the server, shown as received.
  final String? message;
  final Failure? failure;

  @override
  List<Object?> get props => [reason, message, failure];
}

final class PurchaseCancelled extends PurchaseState {
  const PurchaseCancelled();
}

final class PurchaseUnavailable extends PurchaseState {
  const PurchaseUnavailable(this.reason, {this.failure});

  final PurchaseUnavailableReason reason;
  final Failure? failure;

  @override
  List<Object?> get props => [reason, failure];
}

/// Play may already hold a purchase of this user that the app has not sent to
/// the server (an earlier unconsumed purchase, or no outcome in time). The
/// page tells the user it is being restored and asks the wallet to recover it
/// (`WalletPlayRecoveryRequested`, which lists `PlayBilling.queryPurchases()`
/// and sends this member's purchases to the server).
final class PurchaseRecovering extends PurchaseState {
  const PurchaseRecovering(this.reason);

  final PlayRecoveryReason reason;

  @override
  List<Object?> get props => [reason];
}
