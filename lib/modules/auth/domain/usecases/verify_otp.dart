import '../entities/account.dart';
import '../entities/otp.dart';
import '../repositories/auth_repository.dart';

/// Checks a sign-in code: signs in, or hands over to registration.
class VerifyLoginOtp {
  const VerifyLoginOtp(this._repository);

  final AuthRepository _repository;

  Future<OtpVerification> call({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _repository.verifyLoginOtp(
    phone: phone,
    challengeId: challengeId,
    otp: otp,
  );
}

/// Checks a phone-link code and signs in.
class VerifyPhoneLinkOtp {
  const VerifyPhoneLinkOtp(this._repository);

  final AuthRepository _repository;

  Future<Account> call({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _repository.verifyPhoneLinkOtp(
    phone: phone,
    challengeId: challengeId,
    otp: otp,
  );
}
