import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/payout_account.dart';

sealed class PayoutAccountState extends Equatable {
  const PayoutAccountState();

  @override
  List<Object?> get props => [];
}

final class PayoutAccountInitial extends PayoutAccountState {
  const PayoutAccountInitial();
}

final class PayoutAccountLoading extends PayoutAccountState {
  const PayoutAccountLoading();
}

final class PayoutAccountLoadFailed extends PayoutAccountState {
  const PayoutAccountLoadFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The form, with the saved (masked) account when there is one.
sealed class PayoutAccountForm extends PayoutAccountState {
  const PayoutAccountForm(this.account);

  final PayoutAccount? account;

  @override
  List<Object?> get props => [account];
}

final class PayoutAccountReady extends PayoutAccountForm {
  const PayoutAccountReady(super.account);
}

final class PayoutAccountSaving extends PayoutAccountForm {
  const PayoutAccountSaving(super.account);
}

/// The server refused; its field errors are in [failure].
final class PayoutAccountSaveFailed extends PayoutAccountForm {
  const PayoutAccountSaveFailed(super.account, this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}

final class PayoutAccountSaved extends PayoutAccountState {
  const PayoutAccountSaved(this.account);

  /// The saved account, masked and unverified until the team checks it.
  final PayoutAccount account;

  @override
  List<Object?> get props => [account];
}
