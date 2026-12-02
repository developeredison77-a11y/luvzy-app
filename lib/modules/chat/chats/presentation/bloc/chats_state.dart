import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/chat_conversation.dart';

/// Conversations asked for per page.
const conversationsPageSize = 20;

sealed class ChatsState extends Equatable {
  const ChatsState();

  @override
  List<Object?> get props => [];
}

final class ChatsInitial extends ChatsState {
  const ChatsInitial();
}

/// The first page (for [search]) is loading.
final class ChatsLoading extends ChatsState {
  const ChatsLoading({this.search = ''});

  final String search;

  @override
  List<Object?> get props => [search];
}

/// The first page could not be loaded.
final class ChatsFailure extends ChatsState {
  const ChatsFailure(this.failure, {this.search = ''});

  final Failure failure;
  final String search;

  @override
  List<Object?> get props => [failure, search];
}

final class ChatsLoaded extends ChatsState {
  const ChatsLoaded({
    required this.items,
    required this.search,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    this.unreadOnly = false,
    this.loadingMore = false,
    this.loadMoreFailure,
  });

  final List<ChatConversation> items;
  final String search;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool unreadOnly;
  final bool loadingMore;

  /// The last "load more" failed (the button stays to retry).
  final Failure? loadMoreFailure;

  bool get hasMore => currentPage < lastPage;

  /// Unread messages in the conversations held.
  int get unreadTotal =>
      items.fold(0, (sum, conversation) => sum + conversation.unreadCount);

  /// What the list shows under the current filter.
  List<ChatConversation> get visible => unreadOnly
      ? [
          for (final conversation in items)
            if (conversation.unreadCount > 0) conversation,
        ]
      : items;

  @override
  List<Object?> get props => [
    items,
    search,
    currentPage,
    lastPage,
    total,
    unreadOnly,
    loadingMore,
    loadMoreFailure,
  ];
}
