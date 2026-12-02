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
final class PurchaseRequested extends PurchaseEvent {
  const PurchaseRequested(this.package, {this.platform});

  final CoinPackage package;
  final String? platform;

  @override
  List<Object?> get props => [package, platform];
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
