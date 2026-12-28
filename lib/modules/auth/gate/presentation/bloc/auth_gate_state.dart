import 'package:equatable/equatable.dart';

import '../../../domain/entities/account.dart';

/// Where the member stands. App-scoped; the router redirects with
/// `gateRedirect` on every change.
sealed class AuthGateState extends Equatable {
  const AuthGateState();

  @override
  List<Object?> get props => [];
}

/// The stored session is being checked.
final class AuthGateChecking extends AuthGateState {
  const AuthGateChecking();
}

/// Signed out. [notice] is the server's message to show once on the
/// signed-out pages (for example "Your account is not active."), or null.
final class AuthGateSignedOut extends AuthGateState {
  const AuthGateSignedOut({this.notice});

  final String? notice;

  @override
  List<Object?> get props => [notice];
}

/// Signed in with every member feature open. [account] is null only while
/// the app started offline with a stored token and has not reached the
/// server yet.
final class AuthGateActive extends AuthGateState {
  const AuthGateActive({this.account});

  final Account? account;

  @override
  List<Object?> get props => [account];
}

/// A girl waiting for the LUVZY team's verification.
final class AuthGateVerificationPending extends AuthGateState {
  const AuthGateVerificationPending(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// A suspended or self-closed account that signed in again: only the lock
/// page, support and the documents are open.
final class AuthGateDeactivated extends AuthGateState {
  const AuthGateDeactivated(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// A member whose verification the LUVZY team removed.
final class AuthGateVerificationRemoved extends AuthGateState {
  const AuthGateVerificationRemoved(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// A verified host who must accept the current Host Terms
/// ([currentVersion]) first.
final class AuthGateHostTermsRequired extends AuthGateState {
  const AuthGateHostTermsRequired(this.account, {required this.currentVersion});

  final Account account;

  /// The version to accept; empty when the server has not said yet.
  final String currentVersion;

  @override
  List<Object?> get props => [account, currentVersion];
}

/// The member has to confirm a date of birth before anything else opens.
final class AuthGateDateOfBirthRequired extends AuthGateState {
  const AuthGateDateOfBirthRequired(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// The confirmed date of birth is under 18: LUVZY stays locked.
final class AuthGateAgeRestricted extends AuthGateState {
  const AuthGateAgeRestricted(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

extension AuthGateStateX on AuthGateState {
  /// The signed-in account, when known.
  Account? get account => switch (this) {
    AuthGateActive(:final account) => account,
    AuthGateVerificationPending(:final account) => account,
    AuthGateDeactivated(:final account) => account,
    AuthGateVerificationRemoved(:final account) => account,
    AuthGateHostTermsRequired(:final account) => account,
    AuthGateDateOfBirthRequired(:final account) => account,
    AuthGateAgeRestricted(:final account) => account,
    AuthGateChecking() || AuthGateSignedOut() => null,
  };

  /// True while a session exists (any gate).
  bool get hasSession => switch (this) {
    AuthGateActive() ||
    AuthGateVerificationPending() ||
    AuthGateDeactivated() ||
    AuthGateVerificationRemoved() ||
    AuthGateHostTermsRequired() ||
    AuthGateDateOfBirthRequired() ||
    AuthGateAgeRestricted() => true,
    AuthGateChecking() || AuthGateSignedOut() => false,
  };
}
