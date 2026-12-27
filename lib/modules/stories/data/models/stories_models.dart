import '../../../../core/api/api_support.dart';
import '../../../../core/media/upload_limits_json.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/stories_page.dart';
import '../../domain/entities/story.dart';
import '../../domain/entities/story_author.dart';
import '../../domain/entities/story_comment.dart';
import '../../domain/entities/story_media_file.dart';
import '../../domain/entities/story_settings.dart';
import '../../domain/entities/story_viewer.dart';

/// Maps the stories API's JSON to domain entities. Media URLs are re-rooted
/// on the configured API origin; text is kept exactly as received.
abstract final class StoriesModels {
  static StorySettings settings(Map<String, Object?> json) => StorySettings(
    enabled: json['enabled'] != false,
    commentsEnabled: json['comments_enabled'] != false,
    reactionsEnabled: json['reactions_enabled'] != false,
    eligible: json['eligible'] != false,
    maxImageBytes: asIntOrNull(json['max_image_bytes']),
    maxVideoBytes: asIntOrNull(json['max_video_bytes']),
    maxVideoSeconds: asIntOrNull(json['max_video_seconds']),
    remainingToday: asIntOrNull(json['submissions_remaining_today']),
    uploadLimits: UploadLimitsJson.fromJson(json['upload_limits']),
  );

  static StoryAuthor author(Object? json) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return StoryAuthor(
      id: asInt(map['id']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      city: asStringOrNull(map['city']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
    );
  }

  static String? _photo(Object? value) {
    final photo = asStringOrNull(value);
    return photo == null || photo.isEmpty
        ? null
        : ApiSupport.resolveMediaUrl(photo);
  }

  static String? _reason(Object? value) {
    final text = asStringOrNull(value)?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  static Story story(Object? json) {
    final map = asMap(json);
    return Story(
      id: asInt(map['id']),
      author: author(map['author']),
      caption: asStringOrNull(map['caption']),
      mediaType: asString(map['media_type']) == 'video'
          ? StoryMedia.video
          : StoryMedia.image,
      mediaUrl: ApiSupport.resolveMediaUrl(asString(map['media_url'])),
      status: switch (asString(map['status'])) {
        'pending' => StoryStatus.pending,
        'rejected' => StoryStatus.rejected,
        'removed' => StoryStatus.removed,
        'expired' => StoryStatus.expired,
        'hidden' => StoryStatus.hidden,
        _ => StoryStatus.approved,
      },
      publishedAt: asDate(map['published_at'])?.toLocal(),
      expiresAt: asDate(map['expires_at'])?.toLocal(),
      approvedAt: asDate(map['approved_at'])?.toLocal(),
      rejectionReason: _reason(map['rejection_reason']),
      isMine: asBool(map['is_mine']),
      // The wire name stays: `is_following` means a favourite.
      isFavourite: asBool(map['is_following']),
      engagement: StoryEngagement(
        viewed: asBool(map['viewed']),
        viewCount: asInt(map['view_count']),
        reaction: asStringOrNull(map['reaction']),
        reactionCount: asInt(map['reaction_count']),
        commentCount: asInt(map['comment_count']),
      ),
    );
  }

  static StoriesPage feed(Map<String, Object?> json) => StoriesPage(
    items: asList(json['data']).map(story).toList(growable: false),
    nextCursor: asStringOrNull(json['next_cursor']),
  );

  static List<Story> stories(Map<String, Object?> json) =>
      asList(json['data']).map(story).toList(growable: false);

  static StoryComment comment(Object? json) {
    final map = asMap(json);
    final author = asMap(map['author']);
    return StoryComment(
      id: asInt(map['id']),
      parentId: asIntOrNull(map['parent_id']),
      body: asString(map['body']),
      createdAt: asDate(map['created_at'])?.toLocal(),
      canDelete: asBool(map['can_delete']),
      replyCount: asInt(map['reply_count']),
      authorId: asInt(author['id']),
      authorName: asString(author['name']),
      authorPhotoUrl: _photo(author['photo']),
    );
  }

  /// The backend nests the paginator under `data`.
  static CommentsPage commentsPage(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return CommentsPage(
      items: asList(data['data']).map(comment).toList(growable: false),
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
    );
  }

  static StoryViewer viewer(Object? json) {
    final map = asMap(json);
    final member = asMap(map['viewer']);
    final reaction = asStringOrNull(map['reaction']);
    return StoryViewer(
      id: asInt(map['id']),
      memberId: asInt(member['id']),
      name: asString(member['name']),
      photoUrl: _photo(member['photo']),
      viewedAt: asDate(map['viewed_at'])?.toLocal(),
      reaction: reaction == null || reaction.isEmpty ? null : reaction,
    );
  }

  /// The backend nests the paginator under `data`.
  static StoryViewersPage viewersPage(Map<String, Object?> json) {
    final data = asMap(json['data']);
    final items = asList(data['data']).map(viewer).toList(growable: false);
    return StoryViewersPage(
      items: items,
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
      total: asInt(data['total'], items.length),
    );
  }

  static StoryUploadResult upload(Map<String, Object?> json) =>
      StoryUploadResult(
        story: story(json['data']),
        pendingReview: asString(json['moderation_status']) == 'pending',
      );
}
