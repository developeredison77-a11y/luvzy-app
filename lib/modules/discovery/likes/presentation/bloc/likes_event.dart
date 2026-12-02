import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class LikesEvent extends Equatable {
  const LikesEvent();

  @override
  List<Object?> get props => [];
}

final class LikesStarted extends LikesEvent {
  const LikesStarted();
}

final class LikesRetried extends LikesEvent {
  const LikesRetried();
}

final class LikesRefreshRequested extends LikesEvent {
  const LikesRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The search text changed; the list restarts at page one.
final class LikesQueryChanged extends LikesEvent {
  const LikesQueryChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class LikesLoadMoreRequested extends LikesEvent {
  const LikesLoadMoreRequested();
}

/// A member was blocked on their profile: drop them from the list.
final class LikesMemberRemoved extends LikesEvent {
  const LikesMemberRemoved(this.memberId);

  final int memberId;

  @override
  List<Object?> get props => [memberId];
}
