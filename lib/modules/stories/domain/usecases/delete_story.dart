import '../repositories/stories_repository.dart';

class DeleteStory {
  const DeleteStory(this._repository);

  final StoriesRepository _repository;

  Future<void> call(int storyId) => _repository.delete(storyId);
}
