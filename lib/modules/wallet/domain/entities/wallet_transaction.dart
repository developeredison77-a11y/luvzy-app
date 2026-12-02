import 'package:equatable/equatable.dart';

/// One line of the coin ledger. [description] is the server's text.
class WalletTransaction extends Equatable {
  const WalletTransaction({
    required this.id,
    required this.direction,
    required this.coins,
    required this.balanceAfter,
    required this.type,
    required this.description,
    this.createdAt,
  });

  final String id;

  /// `credit` or `debit`.
  final String direction;
  final int coins;
  final int balanceAfter;
  final String type;
  final String description;
  final DateTime? createdAt;

  bool get isCredit => direction == 'credit';

  @override
  List<Object?> get props => [
    id,
    direction,
    coins,
    balanceAfter,
    type,
    description,
    createdAt,
  ];
}
