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

/// Pull to refresh: start again at page one. [done] completes when the
/// reload ended.
final class ChatsRefreshRequested extends ChatsEvent {
  const ChatsRefreshRequested({this.done});

  final Completer<void>? done;

  @override
  List<Object?> get props => [done];
}

/// A realtime change or a read receipt: merge a fresh page one into the
/// loaded list without dropping what is loaded below it.
final class ChatsChangesArrived extends ChatsEvent {
  const ChatsChangesArrived();
}

/// The member read [conversationId] in its thread: clear its unread badge
/// where it sits in the list, whatever page it was loaded on.
final class ChatsConversationRead extends ChatsEvent {
  const ChatsConversationRead(this.conversationId);

  final int conversationId;

  @override
  List<Object?> get props => [conversationId];
}

final class ChatsSearchChanged extends ChatsEvent {
  const ChatsSearchChanged(this.query);

  final String query;

  @override
  List<Object?> get props => [query];
}

/// The reader is near the end of the list: load the next page.
final class ChatsLoadMoreRequested extends ChatsEvent {
  const ChatsLoadMoreRequested();
}

/// "Try again" after loading the next page failed.
final class ChatsLoadMoreRetried extends ChatsEvent {
  const ChatsLoadMoreRetried();
}

/// Show all conversations, or only those with unread messages.
final class ChatsFilterChanged extends ChatsEvent {
  const ChatsFilterChanged({required this.unreadOnly});

  final bool unreadOnly;

  @override
  List<Object?> get props => [unreadOnly];
}
