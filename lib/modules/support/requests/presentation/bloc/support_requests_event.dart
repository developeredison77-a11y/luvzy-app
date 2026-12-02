import 'dart:async';

import 'package:equatable/equatable.dart';

import 'support_requests_state.dart';

sealed class SupportRequestsEvent extends Equatable {
  const SupportRequestsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the list and follow realtime changes.
final class SupportRequestsStarted extends SupportRequestsEvent {
  const SupportRequestsStarted();
}

final class SupportRequestsRetried extends SupportRequestsEvent {
  const SupportRequestsRetried();
}

/// Pull to refresh, a realtime change, or back from a request: reloads
/// while the list stays on screen.
final class SupportRequestsRefreshRequested extends SupportRequestsEvent {
  const SupportRequestsRefreshRequested({this.done});

  final Completer<void>? done;
}

final class SupportRequestsFilterChanged extends SupportRequestsEvent {
  const SupportRequestsFilterChanged(this.filter);

  final SupportRequestFilter filter;

  @override
  List<Object?> get props => [filter];
}
