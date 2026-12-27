import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

/// Every state carries when the account was last checked.
sealed class VerificationPendingState extends Equatable {
  const VerificationPendingState({this.lastChecked});

  final DateTime? lastChecked;

  @override
  List<Object?> get props => [lastChecked];
}

final class VerificationPendingIdle extends VerificationPendingState {
  const VerificationPendingIdle({super.lastChecked});
}

final class VerificationPendingChecking extends VerificationPendingState {
  const VerificationPendingChecking({super.lastChecked});
}

/// A check the member asked for failed.
final class VerificationPendingCheckFailure extends VerificationPendingState {
  const VerificationPendingCheckFailure(this.failure, {super.lastChecked});

  final Failure failure;

  @override
  List<Object?> get props => [failure, lastChecked];
}

final class VerificationPendingSigningOut extends VerificationPendingState {
  const VerificationPendingSigningOut({super.lastChecked});
}

/// Sign out was refused because a call is running (the page shows a toast).
final class VerificationPendingSignOutRefused extends VerificationPendingState {
  const VerificationPendingSignOutRefused({super.lastChecked});
}
