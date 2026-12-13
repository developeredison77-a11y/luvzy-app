import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';
import 'chat_conversation.dart';
import 'chat_message.dart';

/// One page of `GET /chat/conversations`.
class ConversationsPage extends Equatable implements Paged<ChatConversation> {
  const ConversationsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  @override
  final List<ChatConversation> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int total;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [items, currentPage, lastPage, total];
}

/// One page of `GET /chat/conversations/{id}/messages`, oldest first.
class MessagesPage extends Equatable {
  const MessagesPage({
    required this.items,
    required this.hasMore,
    this.nextBeforeId,
    this.nextAfterId,
  });

  final List<ChatMessage> items;
  final bool hasMore;

  /// Pass as `before_id` to load the messages older than this page.
  final int? nextBeforeId;
  final int? nextAfterId;

  @override
  List<Object?> get props => [items, hasMore, nextBeforeId, nextAfterId];
}
