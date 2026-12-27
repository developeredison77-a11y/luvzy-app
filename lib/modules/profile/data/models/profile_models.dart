import '../../../../core/api/api_support.dart';
import '../../../../core/media/upload_limits_json.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/my_profile.dart';
import '../../domain/entities/profile_photo.dart';
import '../../domain/entities/profile_update.dart';

/// Reads the `profile` object of `GET /home`.
abstract final class ProfileDetailsModel {
  static ProfileDetails fromHome(Map<String, Object?> json) {
    final profile = asMap(json['profile']);
    return ProfileDetails(
      bio: asString(profile['bio']),
      occupation: asString(profile['work']),
      interests: asList(profile['interests']).map((e) => '$e').toList(),
      online: profile['online'] == null ? null : asBool(profile['online']),
    );
  }
}

/// Reads `GET /home/profile/photo/status`.
abstract final class ProfilePhotoStatusModel {
  static ProfilePhotoStatus fromJson(Map<String, Object?> json) {
    final photo = asStringOrNull(json['photo']);
    return ProfilePhotoStatus(
      review: switch (asString(json['status'])) {
        'approved' => PhotoReview.approved,
        'pending' => PhotoReview.pending,
        'rejected' => PhotoReview.rejected,
        _ => PhotoReview.none,
      },
      reason: asStringOrNull(json['reason']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      uploadLimits: UploadLimitsJson.fromJson(json['upload_limits']),
    );
  }

  /// `approved` (200) or anything else, which is pending review (202).
  static PhotoReview uploadOutcome(Map<String, Object?> json) =>
      asString(json['status']) == 'approved'
      ? PhotoReview.approved
      : PhotoReview.pending;
}

/// The body `PATCH /home/profile` takes for [update].
Map<String, Object?> profileUpdateBody(ProfileUpdate update) {
  final bio = update.bio.trim();
  final occupation = update.occupation.trim();
  return {
    'date_of_birth': formatApiDate(update.dateOfBirth),
    'city': update.city.trim(),
    'bio': bio.isEmpty ? null : bio,
    'occupation': occupation.isEmpty ? null : occupation,
    'interests': update.interests,
  };
}

String formatApiDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
