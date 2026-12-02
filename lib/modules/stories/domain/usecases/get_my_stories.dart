import '../entities/story.dart';
import '../repositories/stories_repository.dart';

/// The member's own stories, newest first, with their status.
class GetMyStories {
  const GetMyStories(this._repository);

  final StoriesRepository _repository;

  Future<List<Story>> call() => _repository.mine();
}
