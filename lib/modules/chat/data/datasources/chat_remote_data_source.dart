import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// Chat endpoints. Answers are returned as received; the repository maps
/// them.
class ChatRemoteDataSource {
  const ChatRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /chat/conversations`.
  Future<Map<String, Object?>> conversations({
    required String search,
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.conversations,
    query: {
      if (search.isNotEmpty) 'search': search,
      'page': page,
      'per_page': perPage,
    },
  );

  /// `POST /chat/conversations {participant_id}`.
  Future<Map<String, Object?>> open(int participantId) => _api.post(
    ApiSupport.conversations,
    body: {'participant_id': participantId},
  );

  /// `GET /chat/conversations/{id}`.
  Future<Map<String, Object?>> conversation(int id) =>
      _api.get(ApiSupport.conversation(id));

  /// `GET /chat/conversations/{id}/messages`.
  Future<Map<String, Object?>> messages(
    int id, {
    int? afterId,
    int? beforeId,
    required int limit,
  }) => _api.get(
    ApiSupport.conversationMessages(id),
    query: {'after_id': afterId, 'before_id': beforeId, 'limit': limit},
  );

  /// `POST /chat/conversations/{id}/messages`.
  Future<Map<String, Object?>> send(int id, Map<String, Object?> body) =>
      _api.post(ApiSupport.conversationMessages(id), body: body);

  /// `PATCH /chat/conversations/{id}/read`.
  Future<Map<String, Object?>> markRead(int id, {int? throughId}) => _api.patch(
    ApiSupport.conversationRead(id),
    body: {if (throughId != null) 'through_id': throughId},
  );

  /// `POST /chat/conversations/{id}/extensions`.
  Future<Map<String, Object?>> purchaseExtension(
    int id,
    Map<String, Object?> body,
  ) => _api.post(ApiSupport.conversationExtensions(id), body: body);

  /// `POST /chat/conversations/{id}/block {scope}`.
  Future<Map<String, Object?>> block(int id, String scope) =>
      _api.post(ApiSupport.conversationBlock(id), body: {'scope': scope});

  /// `DELETE /chat/conversations/{id}/block`.
  Future<Map<String, Object?>> unblock(int id) =>
      _api.delete(ApiSupport.conversationBlock(id));

  /// `GET /chat/unread-count`.
  Future<Map<String, Object?>> unreadCount() =>
      _api.get(ApiSupport.chatUnreadCount);
}
