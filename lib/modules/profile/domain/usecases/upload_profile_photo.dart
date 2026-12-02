import '../entities/profile_photo.dart';
import '../repositories/profile_repository.dart';

/// Uploads a new profile photo for review.
class UploadProfilePhoto {
  const UploadProfilePhoto(this._repository);

  final ProfileRepository _repository;

  Future<PhotoReview> call(ProfilePhotoFile file) =>
      _repository.uploadPhoto(file);
}
