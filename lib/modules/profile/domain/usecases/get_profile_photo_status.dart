import '../entities/profile_photo.dart';
import '../repositories/profile_repository.dart';

/// Moderation state of the member's profile photo.
class GetProfilePhotoStatus {
  const GetProfilePhotoStatus(this._repository);

  final ProfileRepository _repository;

  Future<ProfilePhotoStatus> call() => _repository.photoStatus();
}
