import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/blocked_member.dart';

sealed class BlockedEvent extends Equatable {
  const BlockedEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the first page and follow realtime changes.
final class BlockedStarted extends BlockedEvent {
  const BlockedStarted();
}

/// Retry after a failed first load.
final class BlockedRetried extends BlockedEvent {
  const BlockedRetried();
}

/// Pull to refresh, or the server said the list changed. Keeps the list on
/// screen while loading.
final class BlockedRefreshRequested extends BlockedEvent {
  const BlockedRefreshRequested({this.done});

  /// Completed when the refresh finished (pull to refresh waits for it).
  final Completer<void>? done;
}

/// The reader scrolled near the end of the list: load the next page.
final class BlockedLoadMoreRequested extends BlockedEvent {
  const BlockedLoadMoreRequested();
}

/// "Try again" under the list after a failed next page.
final class BlockedLoadMoreRetried extends BlockedEvent {
  const BlockedLoadMoreRetried();
}

/// The server said the blocked list changed: merge a fresh page one into the
/// top and keep the rows loaded below it.
final class BlockedChangesArrived extends BlockedEvent {
  const BlockedChangesArrived();
}

final class BlockedUnblockRequested extends BlockedEvent {
  const BlockedUnblockRequested(this.member);

  final BlockedMember member;

  @override
  List<Object?> get props => [member];
}
