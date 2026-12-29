import 'package:equatable/equatable.dart';

import 'coin_order.dart';

/// A Google Play coin order (`POST /wallet/play/orders`): the server order
/// plus what the Play purchase must carry so the server can match it.
class PlayOrder extends Equatable {
  const PlayOrder({
    required this.order,
    required this.productId,
    required this.obfuscatedAccountId,
    required this.obfuscatedProfileId,
  });

  final CoinOrder order;

  /// The Play in-app product id of the pack.
  final String productId;
  final String obfuscatedAccountId;
  final String obfuscatedProfileId;

  @override
  List<Object?> get props => [
    order,
    productId,
    obfuscatedAccountId,
    obfuscatedProfileId,
  ];
}

/// The answer of `POST /wallet/play/purchases`: 200 (credited, [pending]
/// false) or 202 (Play purchase still pending, [pending] true).
class PlayVerifyResult extends Equatable {
  const PlayVerifyResult({
    required this.order,
    required this.pending,
    this.balance,
    this.consumed = false,
  });

  final CoinOrder order;

  /// True for a 202: the server holds the order until Play settles it.
  final bool pending;

  /// The server's new balance, when it sent one.
  final int? balance;

  /// Whether the server already consumed the purchase at Google.
  final bool consumed;

  @override
  List<Object?> get props => [order, pending, balance, consumed];
}

/// Machine-readable `reason` of a 422 from `POST /wallet/play/purchases`.
enum PlayPurchaseRejection {
  purchaseMismatch,
  purchaseCancelled,
  testPurchaseRefused,
  quantityUnsupported,
  orderClosed,
  livePurchaseRefused,
  other;

  static PlayPurchaseRejection fromReason(String? reason) => switch (reason) {
    'purchase_mismatch' => purchaseMismatch,
    'purchase_cancelled' => purchaseCancelled,
    'test_purchase_refused' => testPurchaseRefused,
    'quantity_unsupported' => quantityUnsupported,
    'order_closed' => orderClosed,
    'live_purchase_refused' => livePurchaseRefused,
    _ => other,
  };
}
