import 'package:equatable/equatable.dart';

/// An online member from `GET /home/active-profiles`. The endpoint
/// identifies members by an opaque [profileKey]; a numeric [id] is only
/// present if the backend adds it.
class ActiveProfile extends Equatable {
  const ActiveProfile({
    required this.profileKey,
    required this.name,
    this.id,
    this.age,
    this.photoUrl,
    this.liked = false,
    this.interested = false,
    this.videoEnabled = false,
    this.audioEnabled = false,
    this.chatEnabled = false,
    this.videoRate,
    this.audioRate,
    this.isPaidHost = false,
    this.verified = false,
  });

  final String profileKey;
  final int? id;
  final String name;
  final int? age;
  final String? photoUrl;
  final bool liked;
  final bool interested;
  final bool videoEnabled;
  final bool audioEnabled;
  final bool chatEnabled;

  /// Coins per minute; null when the host takes calls for free.
  final int? videoRate;
  final int? audioRate;
  final bool isPaidHost;
  final bool verified;

  @override
  List<Object?> get props => [
    profileKey,
    id,
    name,
    age,
    photoUrl,
    liked,
    interested,
    videoEnabled,
    audioEnabled,
    chatEnabled,
    videoRate,
    audioRate,
    isPaidHost,
    verified,
  ];
}

/// The answer of `GET /home/active-profiles`: members online now and how
/// many there are in total.
class ActiveProfiles extends Equatable {
  const ActiveProfiles({required this.profiles, required this.online});

  final List<ActiveProfile> profiles;
  final int online;

  @override
  List<Object?> get props => [profiles, online];
}
