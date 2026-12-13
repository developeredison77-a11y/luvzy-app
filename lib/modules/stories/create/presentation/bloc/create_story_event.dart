import 'package:equatable/equatable.dart';

import '../../../domain/entities/story_media_file.dart';

sealed class CreateStoryEvent extends Equatable {
  const CreateStoryEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load what the server allows. With [openGallery] the
/// gallery opens straight away (backing out of it closes the page).
final class CreateStoryStarted extends CreateStoryEvent {
  const CreateStoryStarted({this.openGallery = false});

  final bool openGallery;

  @override
  List<Object?> get props => [openGallery];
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

/// Share the chosen file with [caption]. Sent again after a failure it is
/// a retry of the same upload.
final class StorySubmitted extends CreateStoryEvent {
  const StorySubmitted(this.caption);

  final String caption;

  @override
  List<Object?> get props => [caption];
}
