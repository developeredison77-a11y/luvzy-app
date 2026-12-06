import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';

/// Why the typed amount is not sent.
enum WithdrawAmountIssue {
  /// Not a rupee amount like `500` or `500.50`.
  invalid,

  /// Less than the server's minimum withdrawal.
  belowMinimum,

  /// More than the withdrawable balance (there is no other maximum).
  aboveAvailable,
}

sealed class WithdrawState extends Equatable {
  const WithdrawState();

  @override
  List<Object?> get props => [];
}

final class WithdrawInitial extends WithdrawState {
  const WithdrawInitial();
}

final class WithdrawLoading extends WithdrawState {
  const WithdrawLoading();
}

final class WithdrawLoadFailed extends WithdrawState {
  const WithdrawLoadFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The form: what the server allows and where the money goes.
sealed class WithdrawForm extends WithdrawState {
  const WithdrawForm(this.eligibility, this.payout);

  final WithdrawalEligibility eligibility;

  /// Null until a payout account is saved.
  final PayoutAccount? payout;

  /// The server says she is eligible and has an account to pay.
  bool get canSubmit => eligibility.eligible && payout != null;

  @override
  List<Object?> get props => [eligibility, payout];
}

final class WithdrawReady extends WithdrawForm {
  const WithdrawReady(super.eligibility, super.payout, {this.amountIssue});

  final WithdrawAmountIssue? amountIssue;

  @override
  List<Object?> get props => [...super.props, amountIssue];
}

final class WithdrawSubmitting extends WithdrawForm {
  const WithdrawSubmitting(super.eligibility, super.payout);
}

/// The server (or the network) refused; the form stays for a retry.
final class WithdrawFailed extends WithdrawForm {
  const WithdrawFailed(super.eligibility, super.payout, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

final class WithdrawSucceeded extends WithdrawState {
  const WithdrawSucceeded(this.record);

  final WithdrawalRecord record;

  @override
  List<Object?> get props => [record];
}
