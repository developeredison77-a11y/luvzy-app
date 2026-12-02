import '../entities/story_comment.dart';
import '../repositories/stories_repository.dart';

/// Posts a comment, or a reply when [parentId] is set.
class PostStoryComment {
  const PostStoryComment(this._repository);

  final StoriesRepository _repository;

  Future<StoryComment> call(
    int storyId,
    String body, {
    int? parentId,
    required String idempotencyKey,
  }) => _repository.postComment(
    storyId,
    body,
    parentId: parentId,
    idempotencyKey: idempotencyKey,
  );
}
