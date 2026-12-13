import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/member_presence.dart';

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

/// The reader scrolled near the end of the list: load the next page.
final class LikesLoadMoreRequested extends LikesEvent {
  const LikesLoadMoreRequested();
}

/// "Try again" under the list: retries the page (or reload) that failed.
final class LikesLoadMoreRetried extends LikesEvent {
  const LikesLoadMoreRetried();
}

/// The server said likes changed: merge a fresh page one into the top of the
/// list and keep the rows loaded below it.
final class LikesChangesArrived extends LikesEvent {
  const LikesChangesArrived();
}

/// A member was blocked on their profile: drop them from the list.
final class LikesMemberRemoved extends LikesEvent {
  const LikesMemberRemoved(this.memberId);

  final int memberId;

  @override
  List<Object?> get props => [memberId];
}

/// Members' presence changed: patch the loaded rows. Members who are not
/// loaded are ignored.
final class LikesPresenceArrived extends LikesEvent {
  const LikesPresenceArrived(this.changes);

  final List<MemberPresence> changes;

  @override
  List<Object?> get props => [changes];
}
