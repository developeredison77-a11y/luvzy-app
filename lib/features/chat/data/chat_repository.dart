import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'chat_models.dart';

final chatRepositoryProvider = Provider<ChatRepository>(
  (ref) => ChatRepository(ref.watch(customerApiProvider)),
);

class ChatRepository {
  const ChatRepository(this._api);
  final CustomerApi _api;

  ChatConversation _conversation(Object? json) =>
      ChatConversation.fromJson(json, resolveUrl: _api.resolveUrl);

  /// `GET /chat/conversations`.
  Future<ConversationsPage> conversations({
    String search = '',
    int page = 1,
    int perPage = 20,
  }) async {
    final response = await _api.get(
      '/chat/conversations',
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'page': page,
        'per_page': perPage,
      },
    );
    return ConversationsPage(
      items: asList(response['data']).map(_conversation).toList(),
      currentPage: asInt(response['current_page'], 1),
      lastPage: asInt(response['last_page'], 1),
      total: asInt(response['total']),
    );
  }

  /// `POST /chat/conversations` — opens (or returns) the thread with a member.
  Future<ChatConversation> open(int participantId) async {
    final response = await _api.post(
      '/chat/conversations',
      body: {'participant_id': participantId},
    );
    return _conversation(response['data']);
  }

  Future<ChatConversation> conversation(int id) async =>
      _conversation((await _api.get('/chat/conversations/$id'))['data']);

  /// Newest page when both ids are null, older messages with [beforeId], newer
  /// messages with [afterId].
  Future<MessagesPage> messages(
    int conversationId, {
    int? afterId,
    int? beforeId,
    int limit = 50,
  }) async {
    final response = await _api.get(
      '/chat/conversations/$conversationId/messages',
      query: {'after_id': afterId, 'before_id': beforeId, 'limit': limit},
    );
    return MessagesPage(
      items: asList(response['data']).map(ChatMessageRecord.fromJson).toList(),
      hasMore: asBool(response['has_more']),
      nextBeforeId: asIntOrNull(response['next_before_id']),
      nextAfterId: asIntOrNull(response['next_after_id']),
    );
  }

  Future<ChatMessageRecord> send(
    int conversationId, {
    required String body,
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/chat/conversations/$conversationId/messages',
      body: {'body': body, 'idempotency_key': idempotencyKey},
    );
    return ChatMessageRecord.fromJson(response['data']);
  }

  Future<int> markRead(int conversationId, {int? throughId}) async {
    final response = await _api.patch(
      '/chat/conversations/$conversationId/read',
      body: {if (throughId != null) 'through_id': throughId},
    );
    return asInt(response['read_count']);
  }

  /// `POST /chat/conversations/{id}/block`: `chat` blocks messages only,
  /// `all` blocks the member on LUVZY.
  Future<ChatBlockResult> block(int conversationId, String scope) async =>
      _blockResult(
        await _api.post(
          '/chat/conversations/$conversationId/block',
          body: {'scope': scope},
        ),
      );

  /// `DELETE /chat/conversations/{id}/block`: removes my messages block. The
  /// answer is `blocked: all` when a block on LUVZY remains.
  Future<ChatBlockResult> unblock(int conversationId) async => _blockResult(
    await _api.delete('/chat/conversations/$conversationId/block'),
  );

  ChatBlockResult _blockResult(Map<String, Object?> response) {
    if (response['blocked'] == 'all') {
      return const ChatBlockResult(blockedEverywhere: true);
    }
    final data = response['data'];
    return ChatBlockResult(
      conversation: data is Map ? _conversation(data) : null,
    );
  }

  Future<ChatConversation> purchaseExtension(
    int conversationId, {
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/chat/conversations/$conversationId/extensions',
      body: {'idempotency_key': idempotencyKey},
    );
    return _conversation(response['data']);
  }
}
