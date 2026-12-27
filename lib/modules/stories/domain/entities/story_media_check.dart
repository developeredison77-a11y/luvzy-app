import 'package:equatable/equatable.dart';

import '../../../../core/media/upload_limits.dart';
import 'story.dart';
import 'story_media_file.dart';
import 'story_settings.dart';

/// Why a chosen file cannot be shared as a story.
enum StoryMediaProblem {
  /// Not an image or video type the server lists in its upload limits.
  unsupportedType,
  empty,
  imageTooLarge,
  videoTooLarge,
  videoTooLong,
}

/// A problem with the limit it broke ([limit] is bytes for the size
/// problems and seconds for [StoryMediaProblem.videoTooLong]).
class StoryMediaIssue extends Equatable {
  const StoryMediaIssue(this.problem, {this.limit});

  final StoryMediaProblem problem;
  final int? limit;

  @override
  List<Object?> get props => [problem, limit];
}

/// The checks the website runs before uploading, against the server's
/// effective limits. The server stays the judge: a limit it did not state
/// is not checked here.
abstract final class StoryMediaCheck {
  /// Whether [filename] has an extension the server does not accept (a file
  /// without any extension is judged by the server).
  static bool unsupportedExtension(String filename, UploadLimits limits) {
    final dot = filename.lastIndexOf('.');
    if (dot < 0 || dot == filename.length - 1) return false;
    final extension = filename.substring(dot + 1).toLowerCase();
    return !limits.allowsImageExtension(extension) &&
        !limits.allowsVideoExtension(extension);
  }

  static StoryMediaIssue? validate(
    StoryMediaFile file,
    StorySettings settings,
  ) {
    if (unsupportedExtension(file.filename, settings.uploadLimits)) {
      return const StoryMediaIssue(StoryMediaProblem.unsupportedType);
    }
    if (file.sizeBytes <= 0) {
      return const StoryMediaIssue(StoryMediaProblem.empty);
    }
    if (file.kind == StoryMedia.image) {
      final limit = settings.maxImageBytes;
      if (limit != null && file.sizeBytes > limit) {
        return StoryMediaIssue(StoryMediaProblem.imageTooLarge, limit: limit);
      }
      return null;
    }
    final limit = settings.maxVideoBytes;
    if (limit != null && file.sizeBytes > limit) {
      return StoryMediaIssue(StoryMediaProblem.videoTooLarge, limit: limit);
    }
    final seconds = settings.maxVideoSeconds;
    final duration = file.durationSeconds;
    if (seconds != null && duration != null && duration > seconds) {
      return StoryMediaIssue(StoryMediaProblem.videoTooLong, limit: seconds);
    }
    return null;
  }
}
