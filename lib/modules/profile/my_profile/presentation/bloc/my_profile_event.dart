import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class MyProfileEvent extends Equatable {
  const MyProfileEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the profile and follow live changes.
final class MyProfileStarted extends MyProfileEvent {
  const MyProfileStarted();
}

/// Retry after a failed first load.
final class MyProfileRetried extends MyProfileEvent {
  const MyProfileRetried();
}

/// Pull-to-refresh, a realtime change, or the host's online status may have
/// changed after a call. [done] completes when the reload has finished.
final class MyProfileRefreshRequested extends MyProfileEvent {
  const MyProfileRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The presence switch was flipped.
final class MyProfilePresenceChanged extends MyProfileEvent {
  const MyProfilePresenceChanged(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

/// Presence the server applied elsewhere in the app (shell header, home,
/// settings). Internal: the bloc raises it from its own subscription.
final class MyProfilePresenceApplied extends MyProfileEvent {
  const MyProfilePresenceApplied(this.online);

  final bool online;

  @override
  List<Object?> get props => [online];
}

final class MyProfileSignOutRequested extends MyProfileEvent {
  const MyProfileSignOutRequested();
}

/// A call started or ended: a host's presence switch locks while it runs.
/// Internal: the bloc raises it from its own subscription.
final class MyProfileCallInProgressChanged extends MyProfileEvent {
  const MyProfileCallInProgressChanged(this.inProgress);

  final bool inProgress;

  @override
  List<Object?> get props => [inProgress];
}
