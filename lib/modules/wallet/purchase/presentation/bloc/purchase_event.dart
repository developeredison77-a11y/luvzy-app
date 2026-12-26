import 'package:equatable/equatable.dart';

import '../../../domain/entities/coin_package.dart';
import '../../../domain/services/razorpay_gateway.dart';

sealed class PurchaseEvent extends Equatable {
  const PurchaseEvent();

  @override
  List<Object?> get props => [];
}

/// The member confirmed a coin pack. [platform] is what the server said it
/// saw (`payments.platform`); the app's own platform is used when null.
///
/// [playBilling] and [alternativeBilling] are the server's
/// `payments.play_billing.enabled` and `.alternative_billing`: with
/// [playBilling] false the purchase goes through Razorpay as before.
final class PurchaseRequested extends PurchaseEvent {
  const PurchaseRequested(
    this.package, {
    this.platform,
    this.playBilling = false,
    this.alternativeBilling = false,
  });

  final CoinPackage package;
  final String? platform;
  final bool playBilling;
  final bool alternativeBilling;

  @override
  List<Object?> get props => [
    package,
    platform,
    playBilling,
    alternativeBilling,
  ];
}

/// Razorpay Checkout reported a result.
final class PurchaseGatewayEventReceived extends PurchaseEvent {
  const PurchaseGatewayEventReceived(this.event);

  final RazorpayEvent event;

  @override
  List<Object?> get props => [event];
}

/// The page showed a finished result: back to idle.
final class PurchaseAcknowledged extends PurchaseEvent {
  const PurchaseAcknowledged();
}
