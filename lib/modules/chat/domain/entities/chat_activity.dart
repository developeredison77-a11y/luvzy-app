import 'package:equatable/equatable.dart';

/// Things that happened in chats which other parts of the app react to.
/// Published by the chat blocs, read with `WatchChatActivity`.
sealed class ChatActivity extends Equatable {
  const ChatActivity();

  @override
  List<Object?> get props => [];
}

/// Coins were (or may have been) spent in a chat: a message that paid for a
/// package, or a bought extension. The wallet balance should be reloaded.
final class ChatCoinsSpent extends ChatActivity {
  const ChatCoinsSpent();
}

/// The member read messages in a conversation here: unread counts (the
/// chats list, the header badge) should be reloaded.
final class ChatMessagesRead extends ChatActivity {
  const ChatMessagesRead(this.count, {this.conversationId});

  /// How many messages the server marked read.
  final int count;

  /// The conversation that was read, when known. The chats list clears its
  /// unread badge in place, even when the row is below the first page.
  final int? conversationId;

  @override
  List<Object?> get props => [count, conversationId];
}
