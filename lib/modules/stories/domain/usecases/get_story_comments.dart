import '../entities/story_comment.dart';
import '../repositories/stories_repository.dart';

/// Top-level comments of a story, or the replies to one comment.
class GetStoryComments {
  const GetStoryComments(this._repository);

  final StoriesRepository _repository;

  Future<CommentsPage> call(int storyId, {int? commentId, int page = 1}) =>
      commentId == null
      ? _repository.comments(storyId, page: page)
      : _repository.replies(storyId, commentId, page: page);
}
