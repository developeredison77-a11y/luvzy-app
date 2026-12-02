import '../entities/story_activity.dart';
import '../repositories/stories_repository.dart';

/// Publishes [StoryActivity] for `WatchStoryActivity` listeners.
class ReportStoryActivity {
  const ReportStoryActivity(this._repository);

  final StoriesRepository _repository;

  void call(StoryActivity activity) => _repository.reportActivity(activity);
}
