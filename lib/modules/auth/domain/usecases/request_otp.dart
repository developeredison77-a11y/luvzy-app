import '../entities/otp.dart';
import '../repositories/auth_repository.dart';

/// Sends a sign-in code to a 10-digit Indian mobile number.
class RequestLoginOtp {
  const RequestLoginOtp(this._repository);

  final AuthRepository _repository;

  Future<OtpChallenge> call(String nationalDigits) =>
      _repository.requestLoginOtp(IndianPhone.e164(nationalDigits));
}

/// Sends a code to link a mobile number to an account created with email
/// and password.
class RequestPhoneLinkOtp {
  const RequestPhoneLinkOtp(this._repository);

  final AuthRepository _repository;

  Future<OtpChallenge> call({
    required String email,
    required String password,
    required String nationalDigits,
  }) => _repository.requestPhoneLinkOtp(
    email: email.trim().toLowerCase(),
    password: password,
    phone: IndianPhone.e164(nationalDigits),
  );
}
