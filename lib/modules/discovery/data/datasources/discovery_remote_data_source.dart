import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// Discovery endpoints. Answers are returned as received; the repository
/// maps them.
class DiscoveryRemoteDataSource {
  const DiscoveryRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /home/explore` with [query] (repeated keys allowed).
  Future<Map<String, Object?>> explore(Map<String, Object?> query) =>
      _api.get(ApiSupport.explore, query: query);

  /// `GET /home/likes-received`.
  Future<Map<String, Object?>> likesReceived(Map<String, Object?> query) =>
      _api.get(ApiSupport.likesReceived, query: query);

  /// `GET /home/active-profiles`, optionally capped to [limit] profiles.
  Future<Map<String, Object?>> activeProfiles({int? limit}) => _api.get(
    ApiSupport.activeProfiles,
    query: limit == null ? null : {'limit': limit},
  );

  /// `GET /home/profiles/{id}`.
  Future<Map<String, Object?>> memberProfile(int id) =>
      _api.get(ApiSupport.memberProfile(id));

  /// `PUT /home/interactions/{id}`.
  Future<Map<String, Object?>> setInteraction(
    int id,
    String type,
    bool active,
  ) => _api.put(
    ApiSupport.interaction(id),
    body: {'type': type, 'active': active},
  );

  /// `PUT /home/active-profiles/{key}/interest`.
  Future<Map<String, Object?>> setActiveProfileInterest(
    String key,
    bool active,
  ) => _api.put(
    ApiSupport.activeProfileInterest(Uri.encodeComponent(key)),
    body: {'active': active},
  );

  /// `PUT /home/active-profiles/{key}/like`.
  Future<Map<String, Object?>> setActiveProfileLike(String key, bool active) =>
      _api.put(
        ApiSupport.activeProfileLike(Uri.encodeComponent(key)),
        body: {'active': active},
      );
}
