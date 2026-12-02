import 'package:equatable/equatable.dart';

sealed class WithdrawEvent extends Equatable {
  const WithdrawEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: read the server's eligibility and the payout account.
final class WithdrawStarted extends WithdrawEvent {
  const WithdrawStarted();
}

final class WithdrawRetried extends WithdrawEvent {
  const WithdrawRetried();
}

/// The member asked to withdraw [amount] (rupees as typed, e.g. `500.50`).
final class WithdrawSubmitted extends WithdrawEvent {
  const WithdrawSubmitted(this.amount);

  final String amount;

  @override
  List<Object?> get props => [amount];
}
