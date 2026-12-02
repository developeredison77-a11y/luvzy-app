import '../../../../core/errors/failure.dart';
import '../../../auth/domain/usecases/get_current_account.dart';
import '../entities/my_profile.dart';
import '../repositories/profile_repository.dart';

/// The signed-in member's profile: the account fields (from the auth
/// module) merged with the details only `GET /home` reports. When the
/// details are unavailable the account fields alone are returned.
class GetMyProfile {
  const GetMyProfile(this._repository, this._getCurrentAccount);

  final ProfileRepository _repository;
  final GetCurrentAccount _getCurrentAccount;

  /// [refresh] reads the account from the server again.
  Future<MyProfile> call({bool refresh = true}) async {
    final account = await _getCurrentAccount(refresh: refresh);
    var details = const ProfileDetails();
    try {
      details = await _repository.details();
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) rethrow;
    }
    return MyProfile(
      id: account.id,
      name: account.name,
      role: account.role.isEmpty ? 'boy' : account.role,
      dateOfBirth: account.dateOfBirth,
      city: account.city ?? '',
      bio: details.bio,
      occupation: details.occupation,
      interests: details.interests,
      photoUrl: account.photoUrl,
      online: details.online ?? true,
    );
  }
}
