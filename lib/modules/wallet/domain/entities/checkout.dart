import 'package:equatable/equatable.dart';

import 'coin_order.dart';

/// Server-built Razorpay Checkout options. Only the public key id is
/// present; the secret never reaches the app.
class CheckoutPayload extends Equatable {
  const CheckoutPayload({
    required this.key,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.name,
    required this.description,
    required this.prefill,
    required this.notes,
  });

  final String key;
  final String orderId;
  final int amount;
  final String currency;
  final String name;
  final String description;
  final Map<String, Object?> prefill;
  final Map<String, Object?> notes;

  /// True when there is nothing to open (a replayed, already settled order).
  bool get isEmpty => key.isEmpty || orderId.isEmpty;

  Map<String, Object?> toCheckoutOptions() => {
    'key': key,
    'amount': amount,
    'currency': currency,
    'order_id': orderId,
    'name': name,
    'description': description,
    'prefill': prefill,
    'notes': notes,
  };

  @override
  List<Object?> get props => [
    key,
    orderId,
    amount,
    currency,
    name,
    description,
    prefill,
    notes,
  ];
}

class CreatedOrder extends Equatable {
  const CreatedOrder({required this.order, required this.checkout});

  final CoinOrder order;
  final CheckoutPayload checkout;

  @override
  List<Object?> get props => [order, checkout];
}

/// The verify answer: `paid` (200) or `processing` (202).
class VerifyResult extends Equatable {
  const VerifyResult({required this.order, this.balance});

  final CoinOrder order;

  /// The server's new balance, when it sent one.
  final int? balance;

  @override
  List<Object?> get props => [order, balance];
}
