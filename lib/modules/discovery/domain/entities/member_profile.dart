import 'package:equatable/equatable.dart';

/// A member as `GET /home/explore`, `/home/likes-received` and
/// `/home/profiles/{id}` describe them.
///
/// [actions], [videoRate] and [audioRate] are only known for explore results
/// (`available_actions`, `*_coins_per_minute`); the detail endpoint carries
/// them too on current backends, older ones omit them.
class MemberProfile extends Equatable {
  const MemberProfile({
    required this.id,
    required this.name,
    this.age,
    this.city = '',
    this.bio = '',
    this.work = '',
    this.interests = const [],
    this.photoUrl,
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

  static const roleGirl = 'girl';
  static const actionVideo = 'video';
  static const actionAudio = 'audio';
  static const actionChat = 'chat';

  final int id;
  final String name;
  final int? age;
  final String city;
  final String bio;
  final String work;
  final List<String> interests;
  final String? photoUrl;
  final String? role;
  final bool online;
  final bool verified;
  final bool isPaidHost;

  /// `video`, `audio`, `chat`; null when the source did not say.
  final List<String>? actions;

  /// Coins per minute; 0 means the member takes calls for free.
  final int? videoRate;
  final int? audioRate;

  /// The viewer's own like / interest for this member, when the source said.
  final bool? liked;
  final bool? interestSent;

  bool get isGirl => role == roleGirl;
  bool get canVideo => actions == null || actions!.contains(actionVideo);
  bool get canAudio => actions == null || actions!.contains(actionAudio);
  bool get canChat => actions == null || actions!.contains(actionChat);

  /// Whether any call type is on offer.
  bool get canCall => canVideo || canAudio;

  /// The detail endpoint may omit call availability and rates; carry them
  /// over from the list result the member opened this profile from.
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
          photoUrl: photoUrl,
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

  @override
  List<Object?> get props => [
    id,
    name,
    age,
    city,
    bio,
    work,
    interests,
    photoUrl,
    role,
    online,
    verified,
    isPaidHost,
    actions,
    videoRate,
    audioRate,
    liked,
    interestSent,
  ];
}

/// A member's profile with the viewer's own like and interest
/// (`GET /home/profiles/{id}`).
class MemberDetail extends Equatable {
  const MemberDetail({
    required this.profile,
    required this.liked,
    required this.interestSent,
    this.following,
  });

  final MemberProfile profile;
  final bool liked;
  final bool interestSent;

  /// Null means an older server did not provide follow state.
  final bool? following;

  @override
  List<Object?> get props => [profile, liked, interestSent, following];
}
