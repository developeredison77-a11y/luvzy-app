import '../entities/story_activity.dart';
import '../repositories/stories_repository.dart';

/// What the member did with stories on screen: saw one, commented, shared or
/// deleted one. The home stories rail keeps its rings and counts current
/// with it.
class WatchStoryActivity {
  const WatchStoryActivity(this._repository);

  final StoriesRepository _repository;

  Stream<StoryActivity> call() => _repository.watchActivity();
}
