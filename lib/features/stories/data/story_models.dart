import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

/// Reactions the backend accepts (`UpdateStoryReactionRequest`).
const storyReactions = ['❤️', '😂', '😮', '😍', '😢', '🔥'];

/// Report reasons as (API code, catalogue key of the label).
const storyReportCategories = [
  ('inappropriate_media', 'stories.report.inappropriate_media'),
  ('nudity', 'stories.report.nudity'),
  ('harassment', 'stories.report.harassment'),
  ('spam', 'stories.report.spam'),
  ('fake_or_misleading', 'stories.report.fake_or_misleading'),
  ('other', 'stories.report.other'),
];

@immutable
class StorySettings {
  const StorySettings({
    this.enabled = true,
    this.commentsEnabled = true,
    this.reactionsEnabled = true,
  });
  factory StorySettings.fromJson(Map<String, Object?> json) => StorySettings(
    enabled: json['enabled'] != false,
    commentsEnabled: json['comments_enabled'] != false,
    reactionsEnabled: json['reactions_enabled'] != false,
  );
  final bool enabled;
  final bool commentsEnabled;
  final bool reactionsEnabled;
}

@immutable
class StoryAuthor {
  const StoryAuthor({
    required this.id,
    required this.name,
    this.age,
    this.city,
    this.photo,
  });
  factory StoryAuthor.fromJson(
    Object? json, {
    String Function(String)? resolveUrl,
  }) {
    final map = asMap(json);
    final photo = asStringOrNull(map['photo']);
    return StoryAuthor(
      id: asInt(map['id']),
      name: asString(map['name'], 'LUVZY member'),
      age: asIntOrNull(map['age']),
      city: asStringOrNull(map['city']),
      photo: photo == null || resolveUrl == null ? photo : resolveUrl(photo),
    );
  }
  final int id;
  final String name;
  final int? age;
  final String? city;
  final String? photo;
}

enum StoryStatus { pending, approved, rejected, removed, expired }

@immutable
class Story {
  const Story({
    required this.id,
    required this.author,
    required this.mediaType,
    required this.mediaUrl,
    required this.status,
    required this.isMine,
    this.caption,
    this.publishedAt,
    this.expiresAt,
    this.isFollowing = false,
    this.viewed = false,
    this.viewCount = 0,
    this.reaction,
    this.reactionCount = 0,
    this.commentCount = 0,
  });

  factory Story.fromJson(Object? json, {String Function(String)? resolveUrl}) {
    final map = asMap(json);
    final url = asString(map['media_url']);
    return Story(
      id: asInt(map['id']),
      author: StoryAuthor.fromJson(map['author'], resolveUrl: resolveUrl),
      caption: asStringOrNull(map['caption']),
      mediaType: asString(map['media_type']) == 'video'
          ? StoryMedia.video
          : StoryMedia.image,
      mediaUrl: resolveUrl == null ? url : resolveUrl(url),
      status: switch (asString(map['status'])) {
        'pending' => StoryStatus.pending,
        'rejected' => StoryStatus.rejected,
        'removed' => StoryStatus.removed,
        'expired' => StoryStatus.expired,
        _ => StoryStatus.approved,
      },
      publishedAt: asDate(map['published_at'])?.toLocal(),
      expiresAt: asDate(map['expires_at'])?.toLocal(),
      isMine: asBool(map['is_mine']),
      isFollowing: asBool(map['is_following']),
      viewed: asBool(map['viewed']),
      viewCount: asInt(map['view_count']),
      reaction: asStringOrNull(map['reaction']),
      reactionCount: asInt(map['reaction_count']),
      commentCount: asInt(map['comment_count']),
    );
  }

  final int id;
  final StoryAuthor author;
  final String? caption;
  final StoryMedia mediaType;
  final String mediaUrl;
  final StoryStatus status;
  final bool isMine;
  final DateTime? publishedAt;
  final DateTime? expiresAt;
  final bool isFollowing;
  final bool viewed;
  final int viewCount;
  final String? reaction;
  final int reactionCount;
  final int commentCount;

  bool get isVideo => mediaType == StoryMedia.video;

  Story copyWith({
    bool? viewed,
    Object? reaction = _keep,
    int? reactionCount,
    int? commentCount,
  }) => Story(
    id: id,
    author: author,
    caption: caption,
    mediaType: mediaType,
    mediaUrl: mediaUrl,
    status: status,
    isMine: isMine,
    publishedAt: publishedAt,
    expiresAt: expiresAt,
    isFollowing: isFollowing,
    viewed: viewed ?? this.viewed,
    viewCount: viewCount,
    reaction: identical(reaction, _keep) ? this.reaction : reaction as String?,
    reactionCount: reactionCount ?? this.reactionCount,
    commentCount: commentCount ?? this.commentCount,
  );
}

const Object _keep = Object();

enum StoryMedia { image, video }

@immutable
class StoriesPage {
  const StoriesPage({required this.items, this.nextCursor});
  final List<Story> items;
  final String? nextCursor;
}

/// Stories from one author, in the order they are played.
@immutable
class StoryGroup {
  const StoryGroup({required this.author, required this.stories});
  final StoryAuthor author;
  final List<Story> stories;
  bool get viewed => stories.every((story) => story.viewed);
  bool get following => stories.any((story) => story.isFollowing);
}

@immutable
class StoryComment {
  const StoryComment({
    required this.id,
    required this.body,
    required this.authorId,
    required this.authorName,
    required this.canDelete,
    this.parentId,
    this.createdAt,
    this.replyCount = 0,
  });
  factory StoryComment.fromJson(Object? json) {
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
      authorName: asString(author['name'], 'LUVZY member'),
    );
  }
  final int id;
  final int? parentId;
  final String body;
  final DateTime? createdAt;
  final bool canDelete;
  final int replyCount;
  final int authorId;
  final String authorName;
}

@immutable
class CommentsPage {
  const CommentsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });
  final List<StoryComment> items;
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}

/// Result of a story upload.
@immutable
class StoryUploadResult {
  const StoryUploadResult({required this.story, required this.pendingReview});
  final Story story;
  final bool pendingReview;
}
