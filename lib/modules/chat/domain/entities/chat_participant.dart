import 'package:equatable/equatable.dart';

/// The other member of a conversation.
class ChatParticipant extends Equatable {
  const ChatParticipant({
    required this.id,
    required this.name,
    this.role,
    this.age,
    this.photoUrl,
    this.audioEnabled = false,
    this.videoEnabled = false,
    this.audioRate = 0,
    this.videoRate = 0,
    this.deleted = false,
  });

  /// The member deleted their account: no name, photo or profile.
  final bool deleted;

  final int id;
  final String name;

  /// `boy` or `girl` (the server's account type).
  final String? role;
  final int? age;
  final String? photoUrl;
  final bool audioEnabled;
  final bool videoEnabled;

  /// Coins per minute the member charges, 0 when free or unknown.
  final int audioRate;
  final int videoRate;

  bool get isHost => role == 'girl';

  @override
  List<Object?> get props => [
    id,
    name,
    role,
    age,
    photoUrl,
    audioEnabled,
    videoEnabled,
    audioRate,
    videoRate,
    deleted,
  ];
}
