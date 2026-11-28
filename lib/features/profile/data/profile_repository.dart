import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'profile_models.dart';

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(customerApiProvider)),
);

class ProfileRepository {
  const ProfileRepository(this._api);
  final CustomerApi _api;

  /// Account fields from `/app/auth/me`, merged with the introduction,
  /// occupation and interests that only `/home` reports. If `/home` is
  /// unavailable the account fields alone are returned.
  Future<MyProfile> load() async {
    final account = await _api.me();
    var details = const <String, Object?>{};
    try {
      details = asMap((await _api.get('/home'))['profile']);
    } on CustomerApiException catch (error) {
      if (error.isUnauthorized) rethrow;
    }
    return MyProfile.fromJson(
      account,
      details: details,
      resolveUrl: _api.resolveUrl,
    );
  }

  /// `PATCH /home/profile`. The backend requires [dateOfBirth] and [city].
  Future<void> update({
    required DateTime dateOfBirth,
    required String city,
    required String bio,
    required String occupation,
    required List<String> interests,
  }) async {
    await _api.patch(
      '/home/profile',
      body: {
        'date_of_birth': formatDate(dateOfBirth),
        'city': city.trim(),
        'bio': bio.trim().isEmpty ? null : bio.trim(),
        'occupation': occupation.trim().isEmpty ? null : occupation.trim(),
        'interests': interests,
      },
    );
  }

  /// `PATCH /home/presence`. Returns the state the server applied.
  Future<bool> setPresence(bool online) async {
    final response = await _api.patch(
      '/home/presence',
      body: {'online': online},
    );
    return asBool(response['online']);
  }

  Future<ProfilePhotoStatus> photoStatus() async => ProfilePhotoStatus.fromJson(
    await _api.get('/home/profile/photo/status'),
    resolveUrl: _api.resolveUrl,
  );

  /// `POST /home/profile/photo`. Answers `approved` (200) or `pending` (202).
  Future<PhotoReview> uploadPhoto(ApiUpload upload) async {
    final response = await _api.postMultipart(
      '/home/profile/photo',
      uploads: [upload],
      timeout: const Duration(minutes: 2),
    );
    return asString(response['status']) == 'approved'
        ? PhotoReview.approved
        : PhotoReview.pending;
  }
}

String formatDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
