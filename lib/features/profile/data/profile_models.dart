import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';
import '../../../core/utils/validators.dart';

/// The signed-in member's own profile. `GET /app/auth/me` supplies the account
/// fields and `GET /home` the introduction, occupation and interests.
@immutable
class MyProfile {
  const MyProfile({
    required this.id,
    required this.name,
    required this.role,
    this.dateOfBirth,
    this.city = '',
    this.bio = '',
    this.occupation = '',
    this.interests = const [],
    this.photo,
    this.online = true,
  });

  factory MyProfile.fromJson(
    Map<String, Object?> account, {
    Map<String, Object?> details = const {},
    String Function(String)? resolveUrl,
  }) {
    final photo = asStringOrNull(account['photo']);
    return MyProfile(
      id: asInt(account['id']),
      name: asString(account['name']),
      role: asString(account['profile_type'], 'boy'),
      dateOfBirth: DateTime.tryParse(asString(account['date_of_birth'])),
      city: asString(account['city']),
      bio: asString(details['bio']),
      occupation: asString(details['work']),
      interests: asList(details['interests']).map((e) => '$e').toList(),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
      online: details['online'] == null ? true : asBool(details['online']),
    );
  }

  final int id;
  final String name;

  /// `boy` or `girl`.
  final String role;
  final DateTime? dateOfBirth;
  final String city;
  final String bio;
  final String occupation;
  final List<String> interests;
  final String? photo;

  /// Presence the server reports (boys always appear online).
  final bool online;

  bool get isGirl => role == 'girl';

  MyProfile copyWith({bool? online}) => MyProfile(
    id: id,
    name: name,
    role: role,
    dateOfBirth: dateOfBirth,
    city: city,
    bio: bio,
    occupation: occupation,
    interests: interests,
    photo: photo,
    online: online ?? this.online,
  );
  int? get age => dateOfBirth == null ? null : calculateAge(dateOfBirth!);

  /// Discovery, chat and stories need an adult date of birth and a city.
  bool get isComplete => dateOfBirth != null && city.trim().length >= 2;
}

enum PhotoReview { none, approved, pending, rejected }

@immutable
class ProfilePhotoStatus {
  const ProfilePhotoStatus({
    this.review = PhotoReview.none,
    this.reason,
    this.photo,
    this.uploading = false,
  });
  factory ProfilePhotoStatus.fromJson(
    Map<String, Object?> json, {
    String Function(String)? resolveUrl,
  }) {
    final photo = asStringOrNull(json['photo']);
    return ProfilePhotoStatus(
      review: switch (asString(json['status'])) {
        'approved' => PhotoReview.approved,
        'pending' => PhotoReview.pending,
        'rejected' => PhotoReview.rejected,
        _ => PhotoReview.none,
      },
      reason: asStringOrNull(json['reason']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
    );
  }
  final PhotoReview review;
  final String? reason;
  final String? photo;
  final bool uploading;

  ProfilePhotoStatus copyWith({PhotoReview? review, bool? uploading}) =>
      ProfilePhotoStatus(
        review: review ?? this.review,
        reason: reason,
        photo: photo,
        uploading: uploading ?? this.uploading,
      );
}
