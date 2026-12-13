import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/story_comment.dart';

sealed class CommentsState extends Equatable {
  const CommentsState();

  @override
  List<Object?> get props => [];
}

final class CommentsInitial extends CommentsState {
  const CommentsInitial();
}

final class CommentsLoading extends CommentsState {
  const CommentsLoading();
}

/// The first page could not be loaded.
final class CommentsFailure extends CommentsState {
  const CommentsFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The replies of one comment loaded so far (oldest first).
final class ReplyThread extends Equatable {
  const ReplyThread({
    required this.items,
    required this.hasMore,
    this.loadingMore = false,
    this.failure,
  });

  final List<StoryComment> items;
  final bool hasMore;
  final bool loadingMore;

  /// Why the last reply page failed; the page shows an inline retry.
  final Failure? failure;

  @override
  List<Object?> get props => [items, hasMore, loadingMore, failure];
}

/// Comments (newest first) with the reply threads opened so far.
class CommentsLoaded extends CommentsState {
  const CommentsLoaded({
    required this.items,
    required this.replies,
    required this.hasMore,
    this.loadingMore = false,
    this.loadMoreFailure,
    this.posting = false,
    this.loadingReplies = const {},
  });

  final List<StoryComment> items;

  /// Opened reply threads by parent comment id.
  final Map<int, ReplyThread> replies;
  final bool hasMore;
  final bool loadingMore;

  /// Why the last page of comments failed; the page shows an inline retry.
  final Failure? loadMoreFailure;
  final bool posting;

  /// Parent ids whose first page of replies is being loaded.
  final Set<int> loadingReplies;

  @override
  List<Object?> get props => [
    items,
    replies,
    hasMore,
    loadingMore,
    loadMoreFailure,
    posting,
    loadingReplies,
  ];
}

/// A comment or reply was posted: the page clears its field.
final class CommentPosted extends CommentsLoaded {
  CommentPosted(CommentsLoaded from)
    : super(
        items: from.items,
        replies: from.replies,
        hasMore: from.hasMore,
        loadingMore: from.loadingMore,
        loadMoreFailure: from.loadMoreFailure,
        posting: from.posting,
        loadingReplies: from.loadingReplies,
      );
}

/// A comment or reply was deleted on the server (shown once as a toast).
final class CommentDeleted extends CommentsLoaded {
  CommentDeleted(CommentsLoaded from)
    : super(
        items: from.items,
        replies: from.replies,
        hasMore: from.hasMore,
        loadingMore: from.loadingMore,
        loadMoreFailure: from.loadMoreFailure,
        posting: from.posting,
        loadingReplies: from.loadingReplies,
      );
}

/// What a failed comment request was.
enum CommentsAction { post, delete, loadReplies }

/// Posting, deleting or opening a reply thread failed.
final class CommentsActionFailed extends CommentsLoaded {
  CommentsActionFailed(
    CommentsLoaded from, {
    required this.action,
    required this.failure,
  }) : super(
         items: from.items,
         replies: from.replies,
         hasMore: from.hasMore,
         loadingMore: from.loadingMore,
         loadMoreFailure: from.loadMoreFailure,
         posting: from.posting,
         loadingReplies: from.loadingReplies,
       );

  final CommentsAction action;

  final Failure failure;

  @override
  List<Object?> get props => [...super.props, action, failure];
}
