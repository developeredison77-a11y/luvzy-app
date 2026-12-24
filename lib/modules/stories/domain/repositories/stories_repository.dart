import '../entities/stories_page.dart';
import '../entities/story.dart';
import '../entities/story_activity.dart';
import '../entities/story_comment.dart';
import '../entities/story_media_file.dart';
import '../entities/story_report.dart';
import '../entities/story_settings.dart';
import '../entities/story_viewer.dart';

/// Stories, reactions, comments, uploads and reports. Every method throws
/// a `Failure` when the call fails.
abstract class StoriesRepository {
  Future<StorySettings> settings();

  Future<StoriesPage> feed({
    StoryFilter filter = StoryFilter.all,
    String? cursor,
  });

  /// The member's own stories, newest first.
  Future<List<Story>> mine();

  /// [onProgress] gets the share of the file sent so far (0 to 1).
  Future<StoryUploadResult> upload(
    StoryMediaFile media, {
    String caption = '',
    StoryUploadProgress? onProgress,
  });

  Future<void> delete(int storyId);

  Future<void> markViewed(int storyId);

  /// Sets (or clears with null) the member's reaction; returns the story's
  /// reaction count.
  Future<int> react(int storyId, String? reaction);

  Future<CommentsPage> comments(int storyId, {int page = 1});

  Future<CommentsPage> replies(int storyId, int commentId, {int page = 1});

  /// Viewers of the member's own story, newest first. Fails with not found
  /// for a story that is not the member's.
  Future<StoryViewersPage> viewers(int storyId, {int page = 1});

  /// Posts a comment, or a reply when [parentId] is set. A retry of the
  /// same draft reuses [idempotencyKey].
  Future<StoryComment> postComment(
    int storyId,
    String body, {
    int? parentId,
    required String idempotencyKey,
  });

  Future<void> deleteComment(int storyId, int commentId);

  Future<StoryReportResult> report(
    int storyId,
    StoryReportCategory category, {
    String description = '',
  });

  /// Fires when the server says stories changed, or after a socket
  /// reconnect.
  Stream<void> watchChanges();

  Stream<StoryActivity> watchActivity();

  void reportActivity(StoryActivity activity);
}
