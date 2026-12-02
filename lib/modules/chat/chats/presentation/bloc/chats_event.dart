import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class ChatsEvent extends Equatable {
  const ChatsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the first page and start watching changes.
final class ChatsStarted extends ChatsEvent {
  const ChatsStarted();
}

/// Retry after the first load failed.
final class ChatsRetried extends ChatsEvent {
  const ChatsRetried();
}

/// Reload what is shown (pull to refresh, a realtime change, a read
/// receipt). [done] completes when the reload ended.
final class ChatsRefreshRequested extends ChatsEvent {
  const ChatsRefreshRequested({this.done});

  final Completer<void>? done;

  @override
  List<Object?> get props => [done];
}

final class ChatsSearchChanged extends ChatsEvent {
  const ChatsSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

final class ChatsLoadMoreRequested extends ChatsEvent {
  const ChatsLoadMoreRequested();
}

/// Show all conversations, or only those with unread messages.
final class ChatsFilterChanged extends ChatsEvent {
  const ChatsFilterChanged({required this.unreadOnly});

  final bool unreadOnly;

  @override
  List<Object?> get props => [unreadOnly];
}
