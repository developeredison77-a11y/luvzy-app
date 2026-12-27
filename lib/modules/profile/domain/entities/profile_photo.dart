import 'package:equatable/equatable.dart';

import '../../../../core/media/upload_limits.dart';

/// Moderation state of the profile photo.
enum PhotoReview { none, approved, pending, rejected }

/// `GET /home/profile/photo/status`.
class ProfilePhotoStatus extends Equatable {
  const ProfilePhotoStatus({
    this.review = PhotoReview.none,
    this.reason,
    this.photoUrl,
    this.uploadLimits = UploadLimits.fallback,
  });

  final PhotoReview review;

  /// Why the photo was not approved, as the team wrote it.
  final String? reason;
  final String? photoUrl;

  /// The photo size and formats the server accepts (today's formats and no
  /// size check when the server does not publish them).
  final UploadLimits uploadLimits;

  @override
  List<Object?> get props => [review, reason, photoUrl, uploadLimits];
}

/// A photo picked on the device, ready to upload.
class ProfilePhotoFile extends Equatable {
  const ProfilePhotoFile({
    required this.path,
    required this.filename,
    required this.length,
  });

  final String path;
  final String filename;
  final int length;

  /// Whether the photo is over the server's size limit ([maxBytes] null =
  /// no limit known: the server judges).
  bool exceeds(int? maxBytes) => maxBytes != null && length > maxBytes;

  /// The photo's file extension in lower case ('' when it has none).
  String get extension {
    final dot = filename.lastIndexOf('.');
    return dot < 0 ? '' : filename.substring(dot + 1).toLowerCase();
  }

  @override
  List<Object?> get props => [path, filename, length];
}
