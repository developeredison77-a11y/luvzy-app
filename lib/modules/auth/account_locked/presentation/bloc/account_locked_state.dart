import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

/// Every state carries when the account was last checked.
sealed class AccountLockedState extends Equatable {
  const AccountLockedState({this.lastChecked});

  final DateTime? lastChecked;

  @override
  List<Object?> get props => [lastChecked];
}

final class AccountLockedIdle extends AccountLockedState {
  const AccountLockedIdle({super.lastChecked});
}

final class AccountLockedChecking extends AccountLockedState {
  const AccountLockedChecking({super.lastChecked});
}

/// A check the member asked for failed.
final class AccountLockedCheckFailure extends AccountLockedState {
  const AccountLockedCheckFailure(this.failure, {super.lastChecked});

  final Failure failure;

  @override
  List<Object?> get props => [failure, lastChecked];
}

final class AccountLockedSigningOut extends AccountLockedState {
  const AccountLockedSigningOut({super.lastChecked});
}

/// Sign out was refused because a call is running (the page shows a toast).
final class AccountLockedSignOutRefused extends AccountLockedState {
  const AccountLockedSignOutRefused({super.lastChecked});
}
