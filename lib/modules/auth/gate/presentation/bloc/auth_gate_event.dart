import 'package:equatable/equatable.dart';

import '../../../domain/entities/session_change.dart';

sealed class AuthGateEvent extends Equatable {
  const AuthGateEvent();

  @override
  List<Object?> get props => [];
}

/// The app started: check the stored session and start listening.
final class AuthGateStarted extends AuthGateEvent {
  const AuthGateStarted();
}

/// The auth repository reported [change].
final class AuthGateSessionChanged extends AuthGateEvent {
  const AuthGateSessionChanged(this.change);

  final SessionChange change;

  @override
  List<Object?> get props => [change];
}

/// Read the account again (for example the account changed on the server).
final class AuthGateRefreshRequested extends AuthGateEvent {
  const AuthGateRefreshRequested();
}

/// The call an age screen was waiting for has ended.
final class AuthGateCallEnded extends AuthGateEvent {
  const AuthGateCallEnded();
}

/// The signed-out notice was shown.
final class AuthGateNoticeShown extends AuthGateEvent {
  const AuthGateNoticeShown();
}
