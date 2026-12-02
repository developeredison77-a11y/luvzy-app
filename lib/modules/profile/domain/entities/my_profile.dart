import 'package:equatable/equatable.dart';

import '../../../../core/validation/validators.dart';

/// The signed-in member's own profile: the account fields of `GET /auth/me`
/// together with the introduction, occupation, interests and presence that
/// only `GET /home` reports.
class MyProfile extends Equatable {
  const MyProfile({
    required this.id,
    required this.name,
    required this.role,
    this.dateOfBirth,
    this.city = '',
    this.bio = '',
    this.occupation = '',
    this.interests = const [],
    this.photoUrl,
    this.online = true,
  });

  static const roleGirl = 'girl';

  final int id;
  final String name;

  /// `boy` or `girl`.
  final String role;
  final DateTime? dateOfBirth;
  final String city;
  final String bio;
  final String occupation;
  final List<String> interests;
  final String? photoUrl;

  /// Presence the server reports (boys always appear online).
  final bool online;

  bool get isGirl => role == roleGirl;

  int? get age {
    final born = dateOfBirth;
    return born == null ? null : calculateAge(born);
  }

  /// Discovery, chat and stories need an adult date of birth and a city.
  bool get isComplete => dateOfBirth != null && city.trim().length >= 2;

  @override
  List<Object?> get props => [
    id,
    name,
    role,
    dateOfBirth,
    city,
    bio,
    occupation,
    interests,
    photoUrl,
    online,
  ];
}

/// What `GET /home` adds to the account fields.
class ProfileDetails extends Equatable {
  const ProfileDetails({
    this.bio = '',
    this.occupation = '',
    this.interests = const [],
    this.online,
  });

  final String bio;
  final String occupation;
  final List<String> interests;

  /// Null when the server did not say (treated as online).
  final bool? online;

  @override
  List<Object?> get props => [bio, occupation, interests, online];
}
