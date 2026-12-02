import '../../../../core/errors/failure.dart';
import '../../../auth/domain/usecases/refresh_session.dart';
import '../entities/profile_update.dart';
import '../repositories/profile_repository.dart';

/// Saves the editable profile fields, then lets the session re-read the
/// account so the rest of the app sees the new city.
class UpdateMyProfile {
  const UpdateMyProfile(this._repository, this._refreshSession);

  final ProfileRepository _repository;
  final RefreshSession _refreshSession;

  Future<void> call(ProfileUpdate update) async {
    await _repository.update(update);
    try {
      await _refreshSession();
    } on Failure {
      // Saved; the account is re-read the next time it is needed.
    }
  }
}
