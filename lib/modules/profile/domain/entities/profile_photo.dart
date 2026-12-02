import 'package:equatable/equatable.dart';

/// Moderation state of the profile photo.
enum PhotoReview { none, approved, pending, rejected }

/// `GET /home/profile/photo/status`.
class ProfilePhotoStatus extends Equatable {
  const ProfilePhotoStatus({
    this.review = PhotoReview.none,
    this.reason,
    this.photoUrl,
  });

  final PhotoReview review;

  /// Why the photo was not approved, as the team wrote it.
  final String? reason;
  final String? photoUrl;

  @override
  List<Object?> get props => [review, reason, photoUrl];
}

/// A photo picked on the device, ready to upload.
class ProfilePhotoFile extends Equatable {
  const ProfilePhotoFile({
    required this.path,
    required this.filename,
    required this.length,
  });

  /// The server refuses larger photos.
  static const maxBytes = 5 * 1024 * 1024;

  final String path;
  final String filename;
  final int length;

  bool get tooLarge => length > maxBytes;

  @override
  List<Object?> get props => [path, filename, length];
}
