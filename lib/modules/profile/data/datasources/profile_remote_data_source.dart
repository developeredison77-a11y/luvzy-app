import '../../../../core/api/api_support.dart';
import '../../../../core/api/api_upload.dart';
import '../../../../core/api/dio_api_client.dart';

/// Profile endpoints. Answers are returned as received; the repository maps
/// them.
class ProfileRemoteDataSource {
  const ProfileRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /home`.
  Future<Map<String, Object?>> home() => _api.get(ApiSupport.home);

  /// `PATCH /home/profile`.
  Future<Map<String, Object?>> updateProfile(Map<String, Object?> body) =>
      _api.patch(ApiSupport.profile, body: body);

  /// `PATCH /home/presence`.
  Future<Map<String, Object?>> setPresence(bool online) =>
      _api.patch(ApiSupport.presence, body: {'online': online});

  /// `PATCH /home/communication`.
  Future<Map<String, Object?>> setCommunication(Map<String, Object?> body) =>
      _api.patch(ApiSupport.communication, body: body);

  /// `GET /home/profile/photo/status`.
  Future<Map<String, Object?>> photoStatus() =>
      _api.get(ApiSupport.profilePhotoStatus);

  /// `POST /home/profile/photo`, multipart under `profile_image`.
  Future<Map<String, Object?>> uploadPhoto(ApiUpload upload) =>
      _api.postMultipart(
        ApiSupport.profilePhoto,
        uploads: [upload],
        timeout: const Duration(minutes: 2),
      );
}
