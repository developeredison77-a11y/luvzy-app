import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// Safety and account endpoints. Answers are returned as received; the
/// repository maps them.
class SafetyRemoteDataSource {
  const SafetyRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /safety/blocked?include=chat`: messages-only blocks are listed too
  /// (a member who is also fully blocked is listed once, as a full block),
  /// as on the website.
  Future<Map<String, Object?>> blocked({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.blocked,
    query: {'include': 'chat', 'page': page, 'per_page': perPage},
  );

  /// `POST /safety/blocked {user_id, scope}`.
  Future<Map<String, Object?>> block(int userId, String scope) =>
      _api.post(ApiSupport.blocked, body: {'user_id': userId, 'scope': scope});

  /// `DELETE /safety/blocked/{user}`; `?scope=chat` removes only a messages
  /// block, without it the block on LUVZY is removed.
  Future<Map<String, Object?>> unblock(int userId, {required bool chatOnly}) =>
      _api.delete(
        ApiSupport.unblock(userId),
        query: chatOnly ? const {'scope': 'chat'} : null,
      );

  /// `POST /safety/reports`.
  Future<Map<String, Object?>> report(Map<String, Object?> body) =>
      _api.post(ApiSupport.reports, body: body);

  /// `POST /account/deletion`.
  Future<Map<String, Object?>> closeAccount(Map<String, Object?> body) =>
      _api.post(ApiSupport.accountDeletion, body: body);

  /// Runs [action] without reporting this device's own session end (see
  /// [DioApiClient.holdSessionEnd]).
  Future<T> holdSessionEnd<T>(Future<T> Function() action) =>
      _api.holdSessionEnd(action);

  /// Forgets the local token on purpose (the server already revoked it).
  Future<void> clearToken() => _api.clearToken();
}
