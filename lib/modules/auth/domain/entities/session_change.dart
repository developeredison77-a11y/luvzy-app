import 'package:equatable/equatable.dart';

import 'account.dart';

/// What happened to the session, as the auth repository reports it. Only the
/// auth gate turns these into app state.
sealed class SessionChange extends Equatable {
  const SessionChange();

  @override
  List<Object?> get props => [];
}

/// A new token was issued (login, phone link, registration).
final class SessionSignedIn extends SessionChange {
  const SessionSignedIn(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// The account was read again (`GET /auth/me`).
final class SessionAccountUpdated extends SessionChange {
  const SessionAccountUpdated(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// The session is over: signed out, expired, revoked or closed. [notice] is
/// the server's message for the signed-out screens, or null when there is
/// nothing worth announcing.
final class SessionEnded extends SessionChange {
  const SessionEnded({this.notice});

  final String? notice;

  /// Laravel's own body for an unauthenticated request (never localized).
  static const bareUnauthenticated = 'Unauthenticated.';

  /// The notice for a 401 with [message] and [code].
  ///
  /// A bare expired or revoked token is not worth announcing; a specific
  /// reason such as a suspended or closed account is, and the server marks
  /// those with a `code` (for example `account_inactive`). The text itself
  /// is localized by the server, so it is shown but never compared — except
  /// for servers that predate the `code`, whose bare Laravel 401 is kept
  /// quiet.
  static String? noticeFor({String? message, String? code}) {
    final text = message?.trim() ?? '';
    if (text.isEmpty) return null;
    if (code != null && code.isNotEmpty) return text;
    return text == bareUnauthenticated ? null : text;
  }

  @override
  List<Object?> get props => [notice];
}

/// Why a request was locked out with a 403 (the token is kept).
enum AccessLock {
  verificationPending,
  hostTermsRequired,

  /// A suspended or closed account signed in again.
  deactivated,

  /// An admin removed the verification.
  unverified,

  /// No confirmed date of birth yet.
  dateOfBirthRequired,

  /// The confirmed date of birth is under 18.
  ageRestricted,
}

/// A request was refused because the account is behind a gate.
final class SessionLocked extends SessionChange {
  const SessionLocked(this.lock);

  final AccessLock lock;

  @override
  List<Object?> get props => [lock];
}

/// A request was refused until the current Terms and Community Guidelines
/// are accepted. No gate: the member keeps the app and is asked to accept.
final class SessionTermsRequired extends SessionChange {
  const SessionTermsRequired();
}

/// The outcome of checking the stored session at start.
sealed class SessionRestore extends Equatable {
  const SessionRestore();

  @override
  List<Object?> get props => [];
}

/// No token is stored.
final class SessionNotFound extends SessionRestore {
  const SessionNotFound();
}

/// The token is valid.
final class SessionRestored extends SessionRestore {
  const SessionRestored(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// The server could not be reached; the token is kept and the member
/// continues until a request is actually rejected.
final class SessionRestoredOffline extends SessionRestore {
  const SessionRestoredOffline();
}

/// The server rejected the token (it was cleared).
final class SessionRejected extends SessionRestore {
  const SessionRejected({this.notice});

  final String? notice;

  @override
  List<Object?> get props => [notice];
}
