import 'package:equatable/equatable.dart';

/// Things that happened to stories which other parts of the app react to
/// (the stories rail, counters). Published by the stories blocs, read with
/// `WatchStoryActivity`.
sealed class StoryActivity extends Equatable {
  const StoryActivity();

  @override
  List<Object?> get props => [];
}

/// The member saw a story.
final class StoryViewed extends StoryActivity {
  const StoryViewed(this.storyId);

  final int storyId;

  @override
  List<Object?> get props => [storyId];
}

/// Comments were added (positive [delta]) or removed to a story.
final class StoryCommentsChanged extends StoryActivity {
  const StoryCommentsChanged(this.storyId, this.delta);

  final int storyId;
  final int delta;

  @override
  List<Object?> get props => [storyId, delta];
}

/// The member deleted one of their stories.
final class StoryDeleted extends StoryActivity {
  const StoryDeleted(this.storyId);

  final int storyId;

  @override
  List<Object?> get props => [storyId];
}

/// The member shared a new story.
final class StoryPublished extends StoryActivity {
  const StoryPublished(this.storyId);

  final int storyId;

  @override
  List<Object?> get props => [storyId];
}
