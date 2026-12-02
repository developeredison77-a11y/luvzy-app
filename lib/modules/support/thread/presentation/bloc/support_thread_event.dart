import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class SupportThreadEvent extends Equatable {
  const SupportThreadEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened on [reference].
final class SupportThreadStarted extends SupportThreadEvent {
  const SupportThreadStarted(this.reference);

  final String reference;

  @override
  List<Object?> get props => [reference];
}

final class SupportThreadRetried extends SupportThreadEvent {
  const SupportThreadRetried();
}

/// Pull to refresh or a realtime change: reloads quietly.
final class SupportThreadRefreshRequested extends SupportThreadEvent {
  const SupportThreadRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The page is visible and the app in the foreground ([active]), or not.
/// Replies are marked read and polled for only while active.
final class SupportThreadActivityChanged extends SupportThreadEvent {
  const SupportThreadActivityChanged(this.active);

  final bool active;

  @override
  List<Object?> get props => [active];
}

/// The polling timer fired (only used while live updates are down).
final class SupportThreadPollTicked extends SupportThreadEvent {
  const SupportThreadPollTicked();
}

final class SupportThreadMessageSubmitted extends SupportThreadEvent {
  const SupportThreadMessageSubmitted(this.body);

  final String body;

  @override
  List<Object?> get props => [body];
}
