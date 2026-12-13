import 'package:equatable/equatable.dart';

import 'member_profile.dart';

/// A listed member's presence changed (realtime `member.page.updated` with a
/// `members` field): [online] is the effective presence the viewer sees.
class MemberPresence extends Equatable {
  const MemberPresence({required this.id, required this.online});

  final int id;
  final bool online;

  @override
  List<Object?> get props => [id, online];
}

/// Presence patches for loaded list rows.
extension MemberProfilePresence on MemberProfile {
  /// The same member with [online] set (the row's other fields are kept).
  MemberProfile withOnline(bool online) => MemberProfile(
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
    actions: actions,
    videoRate: videoRate,
    audioRate: audioRate,
    liked: liked,
    interestSent: interestSent,
  );
}
