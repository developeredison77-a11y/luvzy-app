import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/account.dart';
import '../../domain/entities/registration.dart';

/// Reads the backend's `user` payload (AppAuthController /
/// CustomerAuthController `userPayload`).
abstract final class AccountModel {
  static Account fromJson(Map<String, Object?> json) {
    final photo = asStringOrNull(json['photo']);
    return Account(
      id: asInt(json['id']),
      name: asString(json['name']),
      role: asString(json['profile_type']),
      email: asStringOrNull(json['email']),
      city: asStringOrNull(json['city']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      dateOfBirth: asDate(json['date_of_birth']),
      notificationsEnabled: asBool(json['notifications_enabled']),
      verificationPending: json['verification_status'] == 'pending',
      hostTerms: _hostTerms(json['host_terms']),
    );
  }

  static HostTermsStatus? _hostTerms(Object? raw) {
    if (raw is! Map) return null;
    final json = asMap(raw);
    return HostTermsStatus(
      accepted: json['status'] == 'accepted',
      currentVersion: asString(json['current_version']),
      acceptedVersion: asStringOrNull(json['accepted_version']),
      acceptedAt: asDate(json['accepted_at']),
    );
  }

  /// `POST /auth/register` body.
  static Map<String, Object?> registrationBody(Registration registration) => {
    'phone': registration.phone,
    'challenge_id': registration.challengeId,
    'registration_token': registration.registrationToken,
    'name': registration.name.trim(),
    'city': registration.city.trim(),
    'account_type': registration.accountType,
    'notifications_enabled': registration.notificationsEnabled,
    'adult_consent': registration.adultConsent,
  };

  /// `PATCH /home/profile` body for the first-profile step. The endpoint
  /// needs the city, which registration already saved.
  static Map<String, Object?> setupBody(ProfileSetup setup, String city) {
    final bio = setup.bio.trim();
    return {
      'date_of_birth': _date(setup.dateOfBirth),
      'city': city.trim(),
      'bio': bio.isEmpty ? null : bio,
      'interests': setup.interests,
    };
  }

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
