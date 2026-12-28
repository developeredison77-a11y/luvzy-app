import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/account.dart';
import '../../domain/entities/communication_settings.dart';
import '../../domain/entities/registration.dart';

/// Reads the backend's `user` payload (AppAuthController /
/// CustomerAuthController `userPayload`).
abstract final class AccountModel {
  static Account fromJson(Map<String, Object?> json) {
    final photo = asStringOrNull(json['photo']);
    final role = asString(json['profile_type']);
    return Account(
      id: asInt(json['id']),
      name: asString(json['name']),
      role: role,
      email: asStringOrNull(json['email']),
      city: asStringOrNull(json['city']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      dateOfBirth: asDate(json['date_of_birth']),
      notificationsEnabled: asBool(json['notifications_enabled']),
      verificationPending: json['verification_status'] == 'pending',
      lock: switch (json['account_lock']) {
        'deactivated' => AccountLock.deactivated,
        'unverified' => AccountLock.unverified,
        _ => AccountLock.none,
      },
      ageCheck: switch (json['age_check']) {
        'required' => AgeCheck.required,
        'restricted' => AgeCheck.restricted,
        _ => AgeCheck.none,
      },
      hostTerms: _hostTerms(json['host_terms']),
      memberTerms: memberTerms(json['member_terms']),
      // Older backends send nothing: a girl is then reachable every way.
      communication: role == Account.roleGirl
          ? communicationFromJson(json['communication'])
          : null,
    );
  }

  /// Reads the `communication` object; a missing object or key means on.
  static CommunicationSettings communicationFromJson(Object? raw) {
    if (raw is! Map) return const CommunicationSettings();
    final json = asMap(raw);
    bool on(String key) => !json.containsKey(key) || asBool(json[key]);
    return CommunicationSettings(
      videoCall: on('video_call_enabled'),
      audioCall: on('audio_call_enabled'),
      chat: on('chat_enabled'),
    );
  }

  /// `PATCH /home/communication` body.
  ///
  /// [expected] is what the app last loaded from the server; the server
  /// refuses the write (409 `stale_settings`) when its values moved on.
  static Map<String, Object?> communicationBody(
    CommunicationSettings settings, {
    CommunicationSettings? expected,
  }) => {
    ..._communicationFlags(settings),
    if (expected != null) 'expected': _communicationFlags(expected),
  };

  static Map<String, Object?> _communicationFlags(
    CommunicationSettings settings,
  ) => {
    'video_call_enabled': settings.videoCall,
    'audio_call_enabled': settings.audioCall,
    'chat_enabled': settings.chat,
  };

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

  /// Reads `member_terms`; a missing object means nothing to accept.
  static MemberTermsStatus? memberTerms(Object? raw) {
    if (raw is! Map) return null;
    final json = asMap(raw);
    return MemberTermsStatus(
      accepted: json['status'] != 'required',
      termsVersion: asString(
        asMap(json['terms_of_service'])['current_version'],
      ),
      guidelinesVersion: asString(
        asMap(json['community_guidelines'])['current_version'],
      ),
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
    'date_of_birth': _date(registration.dateOfBirth),
    'notifications_enabled': registration.notificationsEnabled,
    'adult_consent': registration.adultConsent,
    if (registration.termsAccepted) 'terms_accepted': true,
    if (registration.accountType == Account.roleBoy &&
        (registration.referralCode?.trim().isNotEmpty ?? false))
      'referral_code': registration.referralCode!.trim().toUpperCase(),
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

  /// `POST /profile/date-of-birth` body.
  static Map<String, Object?> dateOfBirthBody(DateTime value) => {
    'date_of_birth': _date(value),
  };

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
