import '../entities/chat_activity.dart';
import '../entities/chat_block.dart';
import '../entities/chat_conversation.dart';
import '../entities/chat_message.dart';
import '../entities/chat_pages.dart';

/// Conversations, messages, paid extensions and chat-scope blocks. Every
/// method throws a `Failure` when the call fails.
abstract class ChatRepository {
  Future<ConversationsPage> conversations({
    String search = '',
    int page = 1,
    int perPage = 20,
  });

  /// Opens (or returns) the conversation with a member.
  Future<ChatConversation> open(int participantId);

  Future<ChatConversation> conversation(int id);

  /// Newest page when both ids are null, older messages with [beforeId],
  /// newer messages with [afterId].
  Future<MessagesPage> messages(
    int conversationId, {
    int? afterId,
    int? beforeId,
    int limit = 50,
  });

  /// Sends [body]. [expectedPackageCoins] is the package price the member
  /// saw; the server refuses (409) when it charges another price.
  Future<ChatMessage> send(
    int conversationId, {
    required String body,
    required String idempotencyKey,
    int? expectedPackageCoins,
  });

  /// Marks incoming messages up to [throughId] read; returns how many.
  Future<int> markRead(int conversationId, {int? throughId});

  /// Buys the next message package at [expectedCoins] (the price shown to
  /// the member; the server refuses with 409 when it changed).
  Future<ChatConversation> purchaseExtension(
    int conversationId, {
    required String idempotencyKey,
    int? expectedCoins,
  });

  Future<ChatBlockResult> block(int conversationId, ChatBlockScope scope);

  /// Removes the viewer's messages block.
  Future<ChatBlockResult> unblock(int conversationId);

  /// Unread incoming messages across all conversations.
  Future<int> unreadCount();

  /// Fires when the server says chats changed, or after a socket reconnect.
  /// With [withWallet] it also fires when the wallet changed (the coin
  /// balance in a conversation's allowance).
  Stream<void> watchChanges({bool withWallet = false});

  /// Whether the live connection is up now (slow safety polling then).
  bool get isLive;

  Stream<ChatActivity> watchActivity();

  /// Tells watchers that [activity] happened.
  void reportActivity(ChatActivity activity);
}
