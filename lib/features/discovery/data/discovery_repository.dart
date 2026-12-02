import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'discovery_models.dart';

final discoveryRepositoryProvider = Provider<DiscoveryRepository>(
  (ref) => DiscoveryRepository(ref.watch(customerApiProvider)),
);

class DiscoveryRepository {
  const DiscoveryRepository(this._api);
  final CustomerApi _api;

  MemberProfile _member(Object? json) =>
      MemberProfile.fromJson(json, resolveUrl: _api.resolveUrl);

  /// `GET /home/explore`.
  Future<ExplorePage> explore(
    ExploreFilters filters, {
    int page = 1,
    int perPage = 8,
    bool favoritesOnly = false,
    bool mutualOnly = false,
  }) async {
    final response = await _api.get(
      '/home/explore',
      query: {
        ...filters.toQuery(),
        'page': page,
        'per_page': perPage,
        // Matches (both liked each other) win over "You liked", as on the
        // website, where the list is one scope or the other.
        if (mutualOnly)
          'mutual_only': 1
        else if (favoritesOnly)
          'favorites_only': 1,
      },
    );
    final meta = asMap(response['meta']);
    final available = asMap(response['filters']);
    return ExplorePage(
      items: asList(
        response['data'],
      ).map(_member).where((p) => p.id > 0).toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
      cities: asList(available['cities']).map((e) => '$e').toList(),
      interests: asList(available['interests']).map((e) => '$e').toList(),
    );
  }

  /// `GET /home/likes-received`: members who liked the signed-in member or
  /// showed interest in them, newest first.
  Future<ReceivedLikesPage> likesReceived({
    int page = 1,
    int perPage = 24,
    String query = '',
  }) async {
    final response = await _api.get(
      '/home/likes-received',
      query: {
        'page': page,
        'per_page': perPage,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );
    final meta = asMap(response['meta']);
    return ReceivedLikesPage(
      items: asList(response['data'])
          .map((e) => ReceivedLike.fromJson(e, resolveUrl: _api.resolveUrl))
          .where((like) => like.profile.id > 0)
          .toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
    );
  }

  /// `GET /home/active-profiles`.
  Future<ActiveProfilesResult> activeProfiles() async {
    final response = await _api.get('/home/active-profiles');
    final profiles = asList(response['data'])
        .map((e) => ActiveProfile.fromJson(e, resolveUrl: _api.resolveUrl))
        .where((p) => p.profileKey.isNotEmpty)
        .toList(growable: false);
    return ActiveProfilesResult(
      profiles: profiles,
      online: asInt(response['online_count'], profiles.length),
    );
  }

  /// `GET /home/profiles/{id}`.
  Future<ProfileDetail> profile(int id) async {
    final response = await _api.get('/home/profiles/$id');
    return ProfileDetail(
      profile: _member(response['data']),
      liked: asBool(response['liked']),
      interestSent: asBool(response['interest_sent']),
    );
  }

  /// `PUT /home/interactions/{id}` (like, interest, follow, block).
  Future<bool> setInteraction(int id, InteractionType type, bool active) async {
    final response = await _api.put(
      '/home/interactions/$id',
      body: {'type': type.name, 'active': active},
    );
    return asBool(response['active']);
  }

  /// `PUT /home/active-profiles/{key}/interest`.
  Future<bool> setActiveProfileInterest(String key, bool active) async {
    final response = await _api.put(
      '/home/active-profiles/${Uri.encodeComponent(key)}/interest',
      body: {'active': active},
    );
    return asBool(response['active']);
  }

  /// `PUT /home/active-profiles/{key}/like`.
  Future<bool> setActiveProfileLike(String key, bool active) async {
    final response = await _api.put(
      '/home/active-profiles/${Uri.encodeComponent(key)}/like',
      body: {'active': active},
    );
    return asBool(response['active']);
  }
}
