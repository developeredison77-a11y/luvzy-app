import 'package:equatable/equatable.dart';

import 'story.dart';

/// A photo or video the member chose to share.
class StoryMediaFile extends Equatable {
  const StoryMediaFile({
    required this.path,
    required this.filename,
    required this.kind,
    required this.sizeBytes,
    this.durationSeconds,
  });

  final String path;
  final String filename;
  final StoryMedia kind;
  final int sizeBytes;

  /// Length of a video, when it could be read.
  final double? durationSeconds;

  @override
  List<Object?> get props => [path, filename, kind, sizeBytes, durationSeconds];
}

/// What the picker was asked for: a photo, a video, or either from one
/// gallery (the way Instagram and Facebook open it).
enum StoryMediaKind { photo, video, any }

/// Reports how much of an upload was sent, from 0 to 1.
typedef StoryUploadProgress = void Function(double fraction);

/// What an upload gave back.
class StoryUploadResult extends Equatable {
  const StoryUploadResult({required this.story, required this.pendingReview});

  final Story story;

  /// The server holds the story for review before it appears.
  final bool pendingReview;

  @override
  List<Object?> get props => [story, pendingReview];
}
