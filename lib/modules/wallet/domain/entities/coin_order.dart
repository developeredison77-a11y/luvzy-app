import 'package:equatable/equatable.dart';

enum CoinOrderStatus {
  created,
  processing,
  paid,
  failed,
  expired,
  refunded,
  partiallyRefunded,

  /// A status this app version does not know.
  other,
}

/// A coin purchase (`order` of the wallet answers; `GET /wallet/orders`).
class CoinOrder extends Equatable {
  const CoinOrder({
    required this.id,
    required this.status,
    required this.packageName,
    required this.coins,
    this.amountMinor = 0,
    this.currency = 'INR',
    this.createdAt,
    this.paidAt,
    this.failureReason,
    this.refundedMinor,
  });

  final int id;
  final CoinOrderStatus status;
  final String packageName;
  final int coins;

  /// What the server charged, in paise.
  final int amountMinor;
  final String currency;
  final DateTime? createdAt;
  final DateTime? paidAt;

  /// The server's text, as received.
  final String? failureReason;
  final int? refundedMinor;

  @override
  List<Object?> get props => [
    id,
    status,
    packageName,
    coins,
    amountMinor,
    currency,
    createdAt,
    paidAt,
    failureReason,
    refundedMinor,
  ];
}
