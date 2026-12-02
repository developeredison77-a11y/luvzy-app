import 'package:equatable/equatable.dart';

import '../../../domain/entities/story_media_file.dart';

sealed class CreateStoryEvent extends Equatable {
  const CreateStoryEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load what the server allows.
final class CreateStoryStarted extends CreateStoryEvent {
  const CreateStoryStarted();
}

final class CreateStoryRetried extends CreateStoryEvent {
  const CreateStoryRetried();
}

/// Choose a photo or a video from the gallery.
final class StoryMediaPickRequested extends CreateStoryEvent {
  const StoryMediaPickRequested(this.kind);

  final StoryMediaKind kind;

  @override
  List<Object?> get props => [kind];
}

/// Drop the chosen file.
final class StoryMediaCleared extends CreateStoryEvent {
  const StoryMediaCleared();
}

/// Share the chosen file with [caption]. Sent again after a failure it is
/// a retry of the same upload.
final class StorySubmitted extends CreateStoryEvent {
  const StorySubmitted(this.caption);

  final String caption;

  @override
  List<Object?> get props => [caption];
}
