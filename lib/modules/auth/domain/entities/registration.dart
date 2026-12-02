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
    required this.adultConsent,
    this.notificationsEnabled = false,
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
  final bool adultConsent;
  final bool notificationsEnabled;

  @override
  List<Object?> get props => [
    phone,
    challengeId,
    registrationToken,
    name,
    city,
    accountType,
    adultConsent,
    notificationsEnabled,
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
