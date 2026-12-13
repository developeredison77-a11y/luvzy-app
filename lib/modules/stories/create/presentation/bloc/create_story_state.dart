import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story_media_check.dart';
import '../../../domain/entities/story_media_file.dart';
import '../../../domain/entities/story_settings.dart';

/// Longest caption the backend accepts.
const storyCaptionLimit = 240;

sealed class CreateStoryState extends Equatable {
  const CreateStoryState();

  @override
  List<Object?> get props => [];
}

final class CreateStoryInitial extends CreateStoryState {
  const CreateStoryInitial();
}

final class CreateStoryLoading extends CreateStoryState {
  const CreateStoryLoading();
}

/// The settings could not be loaded.
final class CreateStoryFailure extends CreateStoryState {
  const CreateStoryFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Why the member cannot share a story.
enum StoryUnavailableReason { disabled, notEligible }

final class CreateStoryUnavailable extends CreateStoryState {
  const CreateStoryUnavailable(this.reason);

  final StoryUnavailableReason reason;

  @override
  List<Object?> get props => [reason];
}

/// What the form is doing.
enum CreateStoryPhase { idle, picking, uploading }

/// Choosing a file and sharing it.
final class CreateStoryForm extends CreateStoryState {
  const CreateStoryForm({
    required this.settings,
    this.media,
    this.issue,
    this.phase = CreateStoryPhase.idle,
    this.failure,
    this.uploadProgress = 0,
    this.uploadFailed = false,
  });

  final StorySettings settings;

  /// The chosen file, kept after a failed upload so it can be retried.
  final StoryMediaFile? media;

  /// Why the last chosen file was refused.
  final StoryMediaIssue? issue;
  final CreateStoryPhase phase;

  /// Why the last upload failed.
  final Failure? failure;

  /// Share of the file sent while uploading, from 0 to 1. At 1 the server
  /// is still processing the upload.
  final double uploadProgress;

  /// [failure] came from sharing the file (not from choosing it), so
  /// sharing again retries it.
  final bool uploadFailed;

  bool get canSubmit => media != null && phase == CreateStoryPhase.idle;

  /// The upload ended without an answer: the story may exist anyway.
  bool get maybePublished => failure?.isConnectionFailure ?? false;

  @override
  List<Object?> get props => [
    settings,
    media,
    issue,
    phase,
    failure,
    uploadProgress,
    uploadFailed,
  ];
}

/// The member backed out of the gallery before choosing anything: the page
/// closes.
final class CreateStoryCancelled extends CreateStoryState {
  const CreateStoryCancelled();
}

/// The story was shared (or sent for review).
final class CreateStoryPublished extends CreateStoryState {
  const CreateStoryPublished(this.result);

  final StoryUploadResult result;

  @override
  List<Object?> get props => [result];
}
