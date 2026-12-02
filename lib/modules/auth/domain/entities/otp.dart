import 'package:equatable/equatable.dart';

import 'account.dart';

/// Indian mobile numbers: the member types 10 digits, the API gets +91.
abstract final class IndianPhone {
  static const countryCode = '+91';

  /// [digits] (10 digits) in E.164 form.
  static String e164(String digits) =>
      '$countryCode${digits.replaceAll(RegExp(r'\D'), '')}';

  /// The 10 national digits of [phone] (with or without +91).
  static String national(String phone) =>
      phone.replaceFirst(RegExp(r'^\+91'), '').replaceAll(RegExp(r'\D'), '');
}

/// A one-time code was requested.
class OtpChallenge extends Equatable {
  const OtpChallenge({required this.challengeId, this.serverMessage});

  final String challengeId;

  /// The server's notice exactly as received (for example the demo-mode
  /// hint with the code to use).
  final String? serverMessage;

  @override
  List<Object?> get props => [challengeId, serverMessage];
}

/// The answer to a verified login code.
sealed class OtpVerification extends Equatable {
  const OtpVerification();
}

/// The number belongs to an account: a token was issued and stored.
final class OtpSignedIn extends OtpVerification {
  const OtpSignedIn(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

/// The number is new: registration continues with a short-lived token.
final class OtpRegistrationRequired extends OtpVerification {
  const OtpRegistrationRequired({
    required this.phone,
    required this.challengeId,
    required this.registrationToken,
  });

  /// E.164 phone number that was verified.
  final String phone;
  final String challengeId;
  final String registrationToken;

  @override
  List<Object?> get props => [phone, challengeId, registrationToken];
}
