import 'package:equatable/equatable.dart';

sealed class ShellEvent extends Equatable {
  const ShellEvent();

  @override
  List<Object?> get props => [];
}

/// The shell appeared: load the profile, the badges and the balance, and
/// follow realtime changes.
final class ShellStarted extends ShellEvent {
  const ShellStarted();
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
