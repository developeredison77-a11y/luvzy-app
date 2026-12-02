import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

/// A member profile as returned by `/home/explore` and `/home/profiles/{id}`.
///
/// [actions], [videoRate] and [audioRate] are only known for explore results
/// (`available_actions`, `*_coins_per_minute`); the detail endpoint omits them.
@immutable
class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.name,
    this.age,
    this.city = '',
    this.bio = '',
    this.work = '',
    this.interests = const [],
    this.photo,
    this.role,
    this.online = false,
    this.verified = false,
    this.isPaidHost = false,
    this.actions,
    this.videoRate,
    this.audioRate,
    this.liked,
    this.interestSent,
  });

  factory MemberProfile.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    final actions = map['available_actions'];
    return MemberProfile(
      id: asInt(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      age: asIntOrNull(map['age']),
      city: asString(map['city']),
      bio: asString(map['bio']),
      work: asString(map['work']),
      interests: asList(map['interests']).map((e) => '$e').toList(),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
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

  final int id;
  final String name;
  final int? age;
  final String city;
  final String bio;
  final String work;
  final List<String> interests;
  final String? photo;
  final String? role;
  final bool online;
  final bool verified;
  final bool isPaidHost;

  /// `video`, `audio`, `chat`; null when the source did not say.
  final List<String>? actions;

  /// Coins per minute; 0 means the member takes calls for free.
  final int? videoRate;
  final int? audioRate;

  /// The viewer's own like / interest for this member, when the list said
  /// (explore results do; older APIs and the detail endpoint may not).
  final bool? liked;
  final bool? interestSent;

  bool get actionsKnown => actions != null;
  bool get canVideo => actions == null || actions!.contains('video');
  bool get canAudio => actions == null || actions!.contains('audio');
  bool get canChat => actions == null || actions!.contains('chat');

  /// The detail endpoint omits call availability and rates; carry them over
  /// from the explore result the member opened this profile from.
  MemberProfile withCallInfoFrom(MemberProfile? other) => other == null
      ? this
      : MemberProfile(
          id: id,
          name: name,
          age: age,
          city: city,
          bio: bio,
          work: work,
          interests: interests,
          photo: photo,
          role: role,
          online: online,
          verified: verified,
          isPaidHost: isPaidHost,
          actions: actions ?? other.actions,
          videoRate: videoRate ?? other.videoRate,
          audioRate: audioRate ?? other.audioRate,
          liked: liked ?? other.liked,
          interestSent: interestSent ?? other.interestSent,
        );

  /// "Name, 26" or just "Name" when the age is unknown.
  String get title => age == null ? name : '$name, $age';
}

@immutable
class ExploreFilters {
  const ExploreFilters({
    this.query = '',
    this.city = 'All',
    this.interest = 'All',
    this.ageRange = 'any',
    this.actions = const [],
    this.onlineOnly = false,
  });
  final String query;
  final String city;
  final String interest;
  final String ageRange;
  final List<String> actions;

  /// Only members who are online now (the website's "Online now" list,
  /// `online_only=1`).
  final bool onlineOnly;

  ExploreFilters copyWith({
    String? query,
    String? city,
    String? interest,
    String? ageRange,
    List<String>? actions,
    bool? onlineOnly,
  }) => ExploreFilters(
    query: query ?? this.query,
    city: city ?? this.city,
    interest: interest ?? this.interest,
    ageRange: ageRange ?? this.ageRange,
    actions: actions ?? this.actions,
    onlineOnly: onlineOnly ?? this.onlineOnly,
  );

  Map<String, Object?> toQuery() => {
    if (query.trim().isNotEmpty) 'q': query.trim(),
    if (city != 'All') 'city': city,
    if (interest != 'All') 'interest': interest,
    if (ageRange != 'any') 'age_range': ageRange,
    if (actions.isNotEmpty) 'actions[]': actions,
    if (onlineOnly) 'online_only': 1,
  };
}

@immutable
class ExplorePage {
  const ExplorePage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    this.cities = const [],
    this.interests = const [],
  });
  final List<MemberProfile> items;
  final int currentPage;
  final int lastPage;
  final int total;
  final List<String> cities;
  final List<String> interests;
  bool get hasMore => currentPage < lastPage;
}

/// A member who liked the signed-in member or showed interest in them
/// (`GET /home/likes-received`).
@immutable
class ReceivedLike {
  const ReceivedLike({
    required this.profile,
    required this.likedYou,
    required this.interestedInYou,
    required this.likedBack,
    this.receivedAt,
  });

  factory ReceivedLike.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    return ReceivedLike(
      profile: MemberProfile.fromJson(map, resolveUrl: resolveUrl),
      likedYou: asBool(map['liked_you']),
      interestedInYou: asBool(map['interested_in_you']),
      likedBack: asBool(map['liked_back']),
      receivedAt: asDate(map['received_at'])?.toLocal(),
    );
  }

  final MemberProfile profile;
  final bool likedYou;
  final bool interestedInYou;

  /// The signed-in member liked them or showed interest in them too.
  final bool likedBack;

  /// When they last liked or showed interest.
  final DateTime? receivedAt;

  /// Why this member is listed, as the website words it.
  String get reason {
    if (likedBack) return likedYou ? '♥ Mutual like' : '✦ Mutual interest';
    if (likedYou && interestedInYou) return '♥ Liked you · Interested';
    return likedYou ? '♥ Liked you' : '✦ Interested in you';
  }
}

@immutable
class ReceivedLikesPage {
  const ReceivedLikesPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });
  final List<ReceivedLike> items;
  final int currentPage;
  final int lastPage;
  final int total;
}

@immutable
class ProfileDetail {
  const ProfileDetail({
    required this.profile,
    required this.liked,
    required this.interestSent,
  });
  final MemberProfile profile;
  final bool liked;
  final bool interestSent;
}

/// An online member from `/home/active-profiles`. The endpoint identifies
/// members by an opaque [profileKey]; a numeric [id] is only present if the
/// backend adds it.
@immutable
class ActiveProfile {
  const ActiveProfile({
    required this.profileKey,
    required this.name,
    this.id,
    this.age,
    this.photo,
    this.liked = false,
    this.interested = false,
    this.videoEnabled = false,
    this.audioEnabled = false,
    this.chatEnabled = false,
    this.videoRate,
    this.audioRate,
    this.isPaidHost = false,
  });

  factory ActiveProfile.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return ActiveProfile(
      profileKey: asString(map['profile_key']),
      id: asIntOrNull(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      age: asIntOrNull(map['age']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
      liked: asBool(map['liked']),
      interested: asBool(map['interested']),
      videoEnabled: asBool(map['video_call_enabled']),
      audioEnabled: asBool(map['audio_call_enabled']),
      chatEnabled: asBool(map['chat_enabled']),
      videoRate: asIntOrNull(map['coins_per_minute_video']),
      audioRate: asIntOrNull(map['coins_per_minute_audio']),
      isPaidHost: asBool(map['is_paid_host']),
    );
  }

  final String profileKey;
  final int? id;
  final String name;
  final int? age;
  final String? photo;
  final bool liked;
  final bool interested;
  final bool videoEnabled;
  final bool audioEnabled;
  final bool chatEnabled;

  /// Coins per minute; null when the host takes calls for free.
  final int? videoRate;
  final int? audioRate;
  final bool isPaidHost;

  ActiveProfile copyWith({bool? liked, bool? interested}) => ActiveProfile(
    profileKey: profileKey,
    id: id,
    name: name,
    age: age,
    photo: photo,
    liked: liked ?? this.liked,
    interested: interested ?? this.interested,
    videoEnabled: videoEnabled,
    audioEnabled: audioEnabled,
    chatEnabled: chatEnabled,
    videoRate: videoRate,
    audioRate: audioRate,
    isPaidHost: isPaidHost,
  );

  String get title => age == null ? name : '$name, $age';
}

@immutable
class ActiveProfilesResult {
  const ActiveProfilesResult({required this.profiles, required this.online});
  final List<ActiveProfile> profiles;
  final int online;
}

enum InteractionType { like, interest, follow, block }
