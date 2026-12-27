import 'package:equatable/equatable.dart';

sealed class ShellEvent extends Equatable {
  const ShellEvent();

  @override
  List<Object?> get props => [];
}

/// The shell appeared: load the profile, the badges and the balance, and
/// follow realtime changes. [roleHint] is the role the auth gate already
/// resolved: it lets the balance and the presence details start at once.
final class ShellStarted extends ShellEvent {
  const ShellStarted({this.roleHint});

  final String? roleHint;

  @override
  List<Object?> get props => [roleHint];
}

final class ShellProfileRefreshRequested extends ShellEvent {
  const ShellProfileRefreshRequested();
}

final class ShellNotificationsRefreshRequested extends ShellEvent {
  const ShellNotificationsRefreshRequested();
}

final class ShellChatsRefreshRequested extends ShellEvent {
  const ShellChatsRefreshRequested();
}

final class ShellWalletRefreshRequested extends ShellEvent {
  const ShellWalletRefreshRequested();
}

/// The server reported the caller's coin balance during a call.
final class ShellBalanceReported extends ShellEvent {
  const ShellBalanceReported(this.balance);

  final int balance;

  @override
  List<Object?> get props => [balance];
}

/// The member read [count] messages: the chats badge drops by that many
/// until the server count arrives.
final class ShellChatsRead extends ShellEvent {
  const ShellChatsRead(this.count);

  final int count;

  @override
  List<Object?> get props => [count];
}

/// The server reported that it set the host offline after missed calls.
final class ShellAutoOfflineReported extends ShellEvent {
  const ShellAutoOfflineReported();
}

/// The girl switched her presence in the header.
final class ShellPresenceToggled extends ShellEvent {
  const ShellPresenceToggled(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// The server applied a presence (from any screen).
final class ShellPresenceApplied extends ShellEvent {
  const ShellPresenceApplied(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// A call started or ended: a host's presence switch locks while it runs.
/// Internal: the bloc raises it from its own subscription.
final class ShellCallInProgressChanged extends ShellEvent {
  const ShellCallInProgressChanged(this.inProgress);

  final bool inProgress;

  @override
  List<Object?> get props => [inProgress];
}
