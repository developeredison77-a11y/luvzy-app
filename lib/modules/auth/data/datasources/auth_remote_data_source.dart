import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';
import '../../../../core/api/session_signal.dart';

/// The mobile auth endpoints (`/api/mobile/v1/auth/*`) and the stored token.
/// Throws `ApiException`.
class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._api);

  final DioApiClient _api;

  Stream<SessionSignal> get sessionSignals => _api.sessionSignals;

  Future<bool> hasToken() => _api.hasToken();

  Future<void> saveToken(String token) => _api.saveToken(token);

  Future<void> clearToken() => _api.clearToken();

  Future<Map<String, Object?>> requestLoginOtp(String phone) =>
      _api.post(ApiSupport.authOtpRequest, body: {'phone': phone}, auth: false);

  /// 200 `{token, user}` or 202 `{registration_required, registration_token}`.
  Future<Map<String, Object?>> verifyLoginOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _api.post(
    ApiSupport.authOtpVerify,
    body: {'phone': phone, 'challenge_id': challengeId, 'otp': otp},
    auth: false,
  );

  Future<Map<String, Object?>> requestPhoneLinkOtp({
    required String email,
    required String password,
    required String phone,
  }) => _api.post(
    ApiSupport.authPhoneLinkRequest,
    body: {'email': email, 'password': password, 'phone': phone},
    auth: false,
  );

  Future<Map<String, Object?>> verifyPhoneLinkOtp({
    required String phone,
    required String challengeId,
    required String otp,
  }) => _api.post(
    ApiSupport.authPhoneLinkVerify,
    body: {'phone': phone, 'challenge_id': challengeId, 'otp': otp},
    auth: false,
  );

  Future<Map<String, Object?>> register(Map<String, Object?> body) =>
      _api.post(ApiSupport.authRegister, body: body, auth: false);

  Future<Map<String, Object?>> me() => _api.get(ApiSupport.authMe);

  Future<void> logout() => _api.post(ApiSupport.authLogout);

  Future<void> confirmDateOfBirth(Map<String, Object?> body) =>
      _api.post(ApiSupport.profileDateOfBirth, body: body);

  Future<void> updateProfile(Map<String, Object?> body) =>
      _api.patch(ApiSupport.profile, body: body);
}
