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

  /// [refresh] reads the account from the server again. [details] false
  /// skips `GET /home` (bio, occupation, interests, presence) for callers
  /// that need the account fields only; those fields then hold their
  /// defaults. The account and the details load in parallel.
  Future<MyProfile> call({bool refresh = true, bool details = true}) async {
    final accountRequest = _getCurrentAccount(refresh: refresh);
    final detailsRequest = details
        ? _loadDetails()
        : Future<ProfileDetails>.value(const ProfileDetails());
    await Future.wait<Object>([accountRequest, detailsRequest]);
    final account = await accountRequest;
    final extra = await detailsRequest;
    return MyProfile(
      id: account.id,
      name: account.name,
      role: account.role.isEmpty ? 'boy' : account.role,
      dateOfBirth: account.dateOfBirth,
      city: account.city ?? '',
      bio: extra.bio,
      occupation: extra.occupation,
      interests: extra.interests,
      photoUrl: account.photoUrl,
      online: extra.online ?? true,
    );
  }

  Future<ProfileDetails> _loadDetails() async {
    try {
      return await _repository.details();
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) rethrow;
      return const ProfileDetails();
    }
  }
}
