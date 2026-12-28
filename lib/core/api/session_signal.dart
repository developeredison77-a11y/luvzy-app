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
/// [code] is one of [codes].
final class AccessGated extends SessionSignal {
  const AccessGated({required String super.code, super.serverMessage});

  static const verificationPending = 'verification_pending';
  static const hostTermsRequired = 'host_terms_required';

  /// A suspended or self-closed account signed in again (lock session).
  static const accountDeactivated = 'account_deactivated';

  /// An admin removed the member's verification (lock session).
  static const accountUnverified = 'account_unverified';

  /// No confirmed date of birth is saved yet.
  static const dateOfBirthRequired = 'date_of_birth_required';

  /// The confirmed date of birth is under 18.
  static const ageRestricted = 'age_restricted';
  static const codes = {
    verificationPending,
    hostTermsRequired,
    accountDeactivated,
    accountUnverified,
    dateOfBirthRequired,
    ageRestricted,
  };
}

/// A 403 `terms_acceptance_required`: the current Terms and Community
/// Guidelines must be accepted first. The session is unaffected.
final class TermsAcceptanceRequired extends SessionSignal {
  const TermsAcceptanceRequired({super.serverMessage}) : super(code: codeName);

  static const codeName = 'terms_acceptance_required';
}
