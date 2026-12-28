import 'package:equatable/equatable.dart';

/// What a new member sends to create the account after the OTP check.
class Registration extends Equatable {
  const Registration({
    required this.phone,
    required this.challengeId,
    required this.registrationToken,
    required this.name,
    required this.city,
    required this.accountType,
    required this.dateOfBirth,
    required this.adultConsent,
    this.termsAccepted = false,
    this.notificationsEnabled = false,
    this.referralCode,
  });

  /// E.164 phone number that was verified.
  final String phone;
  final String challengeId;
  final String registrationToken;
  final String name;

  /// Free text, as typed.
  final String city;

  /// `boy` or `girl`.
  final String accountType;

  /// Calendar date only; sent as `YYYY-MM-DD`.
  final DateTime dateOfBirth;

  final bool adultConsent;

  /// The member agreed to the Terms of Service and Community Guidelines.
  final bool termsAccepted;
  final bool notificationsEnabled;

  /// Optional referral code (boys only; trimmed and uppercase).
  final String? referralCode;

  @override
  List<Object?> get props => [
    phone,
    challengeId,
    registrationToken,
    name,
    city,
    accountType,
    dateOfBirth,
    adultConsent,
    termsAccepted,
    notificationsEnabled,
    referralCode,
  ];
}

/// The optional first-profile details asked right after registration.
class ProfileSetup extends Equatable {
  const ProfileSetup({
    required this.dateOfBirth,
    this.bio = '',
    this.interests = const [],
  });

  final DateTime dateOfBirth;
  final String bio;
  final List<String> interests;

  @override
  List<Object?> get props => [dateOfBirth, bio, interests];
}

/// Interest values the setup page offers. They are stored by the server as
/// sent; pages show localized labels.
abstract final class SetupInterests {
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
