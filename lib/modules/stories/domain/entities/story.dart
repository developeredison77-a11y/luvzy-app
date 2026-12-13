import 'package:equatable/equatable.dart';

import 'story_author.dart';

/// Reactions the backend accepts (`UpdateStoryReactionRequest`).
const storyReactions = ['❤️', '😂', '😮', '😍', '😢', '🔥'];

enum StoryMedia { image, video }

/// Where a story is in its life. The server decides; `pending` and
/// `rejected` only appear if it ever holds stories for review.
enum StoryStatus { pending, approved, rejected, removed, expired, hidden }

/// What viewers did with a story: seen, reacted, commented.
class StoryEngagement extends Equatable {
  const StoryEngagement({
    this.viewed = false,
    this.viewCount = 0,
    this.reaction,
    this.reactionCount = 0,
    this.commentCount = 0,
  });

  /// The signed-in member has seen the story.
  final bool viewed;
  final int viewCount;

  /// The signed-in member's own reaction, if any.
  final String? reaction;
  final int reactionCount;
  final int commentCount;

  /// The story after the member saw it.
  StoryEngagement afterViewed() => StoryEngagement(
    viewed: true,
    viewCount: viewCount,
    reaction: reaction,
    reactionCount: reactionCount,
    commentCount: commentCount,
  );

  /// The story after the member set (or cleared with null) a reaction.
  StoryEngagement afterReaction(String? next) => StoryEngagement(
    viewed: viewed,
    viewCount: viewCount,
    reaction: next,
    reactionCount: reactionCount,
    commentCount: commentCount,
  );

  /// The story with the server's count of reactions.
  StoryEngagement withReactionCount(int count) => StoryEngagement(
    viewed: viewed,
    viewCount: viewCount,
    reaction: reaction,
    reactionCount: count,
    commentCount: commentCount,
  );

  /// The story after comments were added (positive) or removed (negative).
  StoryEngagement afterCommentsChanged(int delta) => StoryEngagement(
    viewed: viewed,
    viewCount: viewCount,
    reaction: reaction,
    reactionCount: reactionCount,
    commentCount: (commentCount + delta).clamp(0, 1 << 30),
  );

  @override
  List<Object?> get props => [
    viewed,
    viewCount,
    reaction,
    reactionCount,
    commentCount,
  ];
}

/// One story: a photo or video with an optional caption.
class Story extends Equatable {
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
    this.approvedAt,
    this.rejectionReason,
    this.isFavourite = false,
    this.engagement = const StoryEngagement(),
  });

  final int id;
  final StoryAuthor author;
  final String? caption;
  final StoryMedia mediaType;
  final String mediaUrl;
  final StoryStatus status;
  final bool isMine;
  final DateTime? publishedAt;
  final DateTime? expiresAt;

  /// When an admin approved the story; the expiry counts from here.
  final DateTime? approvedAt;

  /// Why an admin rejected the story. Only sent for the member's own.
  final String? rejectionReason;
  final bool isFavourite;
  final StoryEngagement engagement;

  bool get isVideo => mediaType == StoryMedia.video;
  bool get viewed => engagement.viewed;
  String? get reaction => engagement.reaction;

  /// Shown to viewers (not awaiting review, removed, hidden or expired).
  bool get isPublic => status == StoryStatus.approved;

  /// The same story with new [engagement] (counts, own reaction, seen).
  Story withEngagement(StoryEngagement next) => Story(
    id: id,
    author: author,
    caption: caption,
    mediaType: mediaType,
    mediaUrl: mediaUrl,
    status: status,
    isMine: isMine,
    publishedAt: publishedAt,
    expiresAt: expiresAt,
    approvedAt: approvedAt,
    rejectionReason: rejectionReason,
    isFavourite: isFavourite,
    engagement: next,
  );

  @override
  List<Object?> get props => [
    id,
    author,
    caption,
    mediaType,
    mediaUrl,
    status,
    isMine,
    publishedAt,
    expiresAt,
    approvedAt,
    rejectionReason,
    isFavourite,
    engagement,
  ];
}
