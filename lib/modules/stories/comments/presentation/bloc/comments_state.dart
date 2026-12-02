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

/// Comments (newest first) with the replies loaded so far.
class CommentsLoaded extends CommentsState {
  const CommentsLoaded({
    required this.items,
    required this.replies,
    required this.currentPage,
    required this.lastPage,
    this.loadingMore = false,
    this.posting = false,
    this.loadingReplies = const {},
  });

  final List<StoryComment> items;

  /// Loaded replies by parent comment id, oldest first.
  final Map<int, List<StoryComment>> replies;
  final int currentPage;
  final int lastPage;
  final bool loadingMore;
  final bool posting;

  /// Parent ids whose replies are being loaded.
  final Set<int> loadingReplies;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [
    items,
    replies,
    currentPage,
    lastPage,
    loadingMore,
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
        currentPage: from.currentPage,
        lastPage: from.lastPage,
        loadingMore: from.loadingMore,
        posting: from.posting,
        loadingReplies: from.loadingReplies,
      );
}

/// What a failed comment request was.
enum CommentsAction { post, delete, loadMore, loadReplies }

/// Posting, deleting or loading more failed.
final class CommentsActionFailed extends CommentsLoaded {
  CommentsActionFailed(
    CommentsLoaded from, {
    required this.action,
    required this.failure,
  }) : super(
         items: from.items,
         replies: from.replies,
         currentPage: from.currentPage,
         lastPage: from.lastPage,
         loadingMore: from.loadingMore,
         posting: from.posting,
         loadingReplies: from.loadingReplies,
       );

  final CommentsAction action;
  final Failure failure;

  @override
  List<Object?> get props => [...super.props, action, failure];
}
