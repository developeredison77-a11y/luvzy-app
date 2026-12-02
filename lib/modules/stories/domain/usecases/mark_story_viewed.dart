import '../repositories/stories_repository.dart';

class MarkStoryViewed {
  const MarkStoryViewed(this._repository);

  final StoriesRepository _repository;

  Future<void> call(int storyId) => _repository.markViewed(storyId);
}
