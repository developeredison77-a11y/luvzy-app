import 'package:equatable/equatable.dart';

/// Session events [DioApiClient] reports on `sessionSignals`. Only the auth
/// module turns them into app state.
sealed class SessionSignal extends Equatable {
  const SessionSignal({this.code, this.serverMessage});

  /// The server's machine-readable `code`, if any.
  final String? code;

  /// The server's message exactly as received (for example "Your account is
  /// not active."), if any.
  final String? serverMessage;

  @override
  List<Object?> get props => [runtimeType, code, serverMessage];
}

/// An authenticated request got 401. The stored token was already cleared.
/// Reported once until a new token is saved.
final class SessionExpired extends SessionSignal {
  const SessionExpired({super.code, super.serverMessage});
}

/// A 403 that locks the account behind a gate; the token is kept.
/// [code] is [verificationPending], [hostTermsRequired], [accountDeactivated]
/// or [accountUnverified].
final class AccessGated extends SessionSignal {
  const AccessGated({required String super.code, super.serverMessage});

  static const verificationPending = 'verification_pending';
  static const hostTermsRequired = 'host_terms_required';

  /// A suspended or self-closed account signed in again (lock session).
  static const accountDeactivated = 'account_deactivated';

  /// An admin removed the member's verification (lock session).
  static const accountUnverified = 'account_unverified';
  static const codes = {
    verificationPending,
    hostTermsRequired,
    accountDeactivated,
    accountUnverified,
  };
}
