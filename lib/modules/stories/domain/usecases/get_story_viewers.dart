import '../entities/story_viewer.dart';
import '../repositories/stories_repository.dart';

/// The members who viewed one of the signed-in member's own stories.
class GetStoryViewers {
  const GetStoryViewers(this._repository);

  final StoriesRepository _repository;

  Future<StoryViewersPage> call(int storyId, {int page = 1}) =>
      _repository.viewers(storyId, page: page);
}
