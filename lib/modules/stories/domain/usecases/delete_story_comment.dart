import '../repositories/stories_repository.dart';

class DeleteStoryComment {
  const DeleteStoryComment(this._repository);

  final StoriesRepository _repository;

  Future<void> call(int storyId, int commentId) =>
      _repository.deleteComment(storyId, commentId);
}
