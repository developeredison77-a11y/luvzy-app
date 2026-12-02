import 'package:equatable/equatable.dart';

/// The editable profile fields (`PATCH /home/profile`). The backend requires
/// [dateOfBirth] and [city].
class ProfileUpdate extends Equatable {
  const ProfileUpdate({
    required this.dateOfBirth,
    required this.city,
    this.bio = '',
    this.occupation = '',
    this.interests = const [],
  });

  final DateTime dateOfBirth;
  final String city;
  final String bio;
  final String occupation;
  final List<String> interests;

  @override
  List<Object?> get props => [dateOfBirth, city, bio, occupation, interests];
}

/// Interests offered when editing a profile (the values the API stores).
abstract final class ProfileInterests {
  static const values = [
    'Travel',
    'Coffee',
    'Music',
    'Art',
    'Food',
    'Books',
    'Fitness',
  ];
}
