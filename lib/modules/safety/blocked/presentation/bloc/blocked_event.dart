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

final class BlockedLoadMoreRequested extends BlockedEvent {
  const BlockedLoadMoreRequested();
}

final class BlockedUnblockRequested extends BlockedEvent {
  const BlockedUnblockRequested(this.member);

  final BlockedMember member;

  @override
  List<Object?> get props => [member];
}
