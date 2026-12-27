import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';

sealed class ShellState extends Equatable {
  const ShellState();

  @override
  List<Object?> get props => [];
}

/// The profile has not loaded yet (or could not): the header shows only
/// what needs no profile.
final class ShellInitial extends ShellState {
  const ShellInitial({this.unreadNotifications = 0});

  final int unreadNotifications;

  @override
  List<Object?> get props => [unreadNotifications];
}

/// What the header and the bottom navigation show. A part that failed to
/// load keeps its last value; an unknown [balance] is null.
final class ShellReady extends ShellState {
  const ShellReady({
    required this.role,
    required this.name,
    required this.online,
    this.photoUrl,
    this.presenceBusy = false,
    this.presenceLocked = false,
    this.balance,
    this.unreadNotifications = 0,
    this.unreadChats = 0,
  });

  /// `boy` or `girl`.
  final String role;
  final String name;
  final String? photoUrl;
  final bool online;
  final bool presenceBusy;

  /// A host in a call cannot change her status; the switch is dimmed.
  final bool presenceLocked;
  final int? balance;
  final int unreadNotifications;
  final int unreadChats;

  bool get isGirl => role == 'girl';

  @override
  List<Object?> get props => [
    role,
    name,
    photoUrl,
    online,
    presenceBusy,
    presenceLocked,
    balance,
    unreadNotifications,
    unreadChats,
  ];
}

/// The server applied a presence change (shown once as a toast).
final class ShellPresenceChanged extends ShellReady {
  const ShellPresenceChanged({
    required super.role,
    required super.name,
    required super.online,
    super.photoUrl,
    super.balance,
    super.unreadNotifications,
    super.unreadChats,
    super.presenceLocked,
  });
}

/// The server set the host offline after calls she declined or missed in a
/// row (shown once as a toast).
final class ShellAutoOffline extends ShellReady {
  const ShellAutoOffline({
    required super.role,
    required super.name,
    required super.online,
    super.photoUrl,
    super.balance,
    super.unreadNotifications,
    super.unreadChats,
    super.presenceLocked,
  });
}

/// The server refused a presence change; the switch is back where it was.
final class ShellPresenceFailed extends ShellReady {
  const ShellPresenceFailed({
    required this.failure,
    required super.role,
    required super.name,
    required super.online,
    super.photoUrl,
    super.balance,
    super.unreadNotifications,
    super.unreadChats,
    super.presenceLocked,
  });

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, failure];
}
