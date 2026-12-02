import 'package:equatable/equatable.dart';

import 'payments_info.dart';

/// The member's coin balance (the server's number) and the payments state.
class WalletSummary extends Equatable {
  const WalletSummary({required this.balance, required this.payments});

  final int balance;
  final PaymentsInfo payments;

  @override
  List<Object?> get props => [balance, payments];
}
