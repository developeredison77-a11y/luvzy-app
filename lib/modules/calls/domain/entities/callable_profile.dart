import 'package:equatable/equatable.dart';

/// A host who can be called right now, from the random-call profile lists.
class CallableProfile extends Equatable {
  const CallableProfile({
    required this.profileKey,
    required this.name,
    this.age,
    this.photo,
    this.videoRate,
    this.audioRate,
    this.videoAvailable = false,
    this.audioAvailable = false,
  });

  final String profileKey;

  /// Empty when the server sent no name; pages show a fallback then.
  final String name;
  final int? age;
  final String? photo;

  /// Coins per minute; null when the host takes calls for free.
  final int? videoRate;
  final int? audioRate;
  final bool videoAvailable;
  final bool audioAvailable;

  @override
  List<Object?> get props => [
    profileKey,
    name,
    age,
    photo,
    videoRate,
    audioRate,
    videoAvailable,
    audioAvailable,
  ];
}
