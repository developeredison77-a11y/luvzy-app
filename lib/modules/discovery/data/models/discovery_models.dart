import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/active_profile.dart';
import '../../domain/entities/explore.dart';
import '../../domain/entities/member_profile.dart';
import '../../domain/entities/received_like.dart';

String? _photo(Object? value) {
  final url = asStringOrNull(value);
  return url == null ? null : ApiSupport.resolveMediaUrl(url);
}

/// Reads a member object of explore, likes-received and the detail endpoint.
abstract final class MemberProfileModel {
  static MemberProfile fromJson(Object? json) {
    final map = asMap(json);
    final actions = map['available_actions'];
    return MemberProfile(
      id: asInt(map['id']),
      // Never shown when the server sends a name; a nameless member is
      // dropped by the page models, so this only keeps parsing total.
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      city: asString(map['city']),
      bio: asString(map['bio']),
      work: asString(map['work']),
      interests: asList(map['interests']).map((e) => '$e').toList(),
      photoUrl: _photo(map['photo']),
      role: asStringOrNull(map['role']),
      online: asBool(map['online']),
      verified: asBool(map['verified']),
      isPaidHost: asBool(map['is_paid_host']),
      actions: actions is List ? actions.map((e) => '$e').toList() : null,
      videoRate: asIntOrNull(map['video_coins_per_minute']),
      audioRate: asIntOrNull(map['audio_coins_per_minute']),
      liked: map.containsKey('liked') ? asBool(map['liked']) : null,
      interestSent: map.containsKey('interest_sent')
          ? asBool(map['interest_sent'])
          : null,
    );
  }

  static MemberDetail detail(Map<String, Object?> json) => MemberDetail(
    profile: fromJson(json['data']),
    liked: asBool(json['liked']),
    interestSent: asBool(json['interest_sent']),
    following: json['following'] == null ? null : asBool(json['following']),
  );
}

/// The query `GET /home/explore` takes for [scope], [filters] and [page].
Map<String, Object?> exploreQuery({
  required ExploreScope scope,
  required ExploreFilters filters,
  required int page,
}) {
  final query = filters.query.trim();
  return {
    if (query.isNotEmpty) 'q': query,
    if (filters.city != ExploreFilters.none) 'city': filters.city,
    if (filters.interest != ExploreFilters.none) 'interest': filters.interest,
    if (filters.ageRange != ExploreFilters.anyAge)
      'age_range': filters.ageRange,
    if (filters.actions.isNotEmpty) 'actions[]': filters.actions,
    'page': page,
    'per_page': scope.perPage,
    // One scope at a time, as on the website.
    ...switch (scope) {
      ExploreScope.mutual => {'mutual_only': 1},
      ExploreScope.online || ExploreScope.onlineNow => {'online_only': 1},
      ExploreScope.liked => {'favorites_only': 1},
      ExploreScope.all => const <String, Object?>{},
    },
  };
}

abstract final class MembersPageModel {
  static MembersPage fromJson(Map<String, Object?> json) {
    final meta = asMap(json['meta']);
    final available = asMap(json['filters']);
    return MembersPage(
      items: asList(json['data'])
          .map(MemberProfileModel.fromJson)
          .where((member) => member.id > 0)
          .toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
      cities: asList(available['cities']).map((e) => '$e').toList(),
      interests: asList(available['interests']).map((e) => '$e').toList(),
    );
  }
}

abstract final class ReceivedLikesPageModel {
  static ReceivedLike like(Object? json) {
    final map = asMap(json);
    return ReceivedLike(
      profile: MemberProfileModel.fromJson(map),
      likedYou: asBool(map['liked_you']),
      interestedInYou: asBool(map['interested_in_you']),
      likedBack: asBool(map['liked_back']),
      receivedAt: asDate(map['received_at'])?.toLocal(),
    );
  }

  static ReceivedLikesPage fromJson(Map<String, Object?> json) {
    final meta = asMap(json['meta']);
    return ReceivedLikesPage(
      items: asList(
        json['data'],
      ).map(like).where((like) => like.profile.id > 0).toList(growable: false),
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
    );
  }
}

abstract final class ActiveProfilesModel {
  static ActiveProfile profile(Object? json) {
    final map = asMap(json);
    return ActiveProfile(
      profileKey: asString(map['profile_key']),
      id: asIntOrNull(map['id']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      photoUrl: _photo(map['photo']),
      liked: asBool(map['liked']),
      interested: asBool(map['interested']),
      videoEnabled: asBool(map['video_call_enabled']),
      audioEnabled: asBool(map['audio_call_enabled']),
      chatEnabled: asBool(map['chat_enabled']),
      videoRate: asIntOrNull(map['coins_per_minute_video']),
      audioRate: asIntOrNull(map['coins_per_minute_audio']),
      isPaidHost: asBool(map['is_paid_host']),
      verified: asBool(map['verified']),
    );
  }

  static ActiveProfiles fromJson(Map<String, Object?> json) {
    final profiles = asList(json['data'])
        .map(profile)
        .where((p) => p.profileKey.isNotEmpty)
        .toList(growable: false);
    return ActiveProfiles(
      profiles: profiles,
      online: asInt(json['online_count'], profiles.length),
    );
  }
}
