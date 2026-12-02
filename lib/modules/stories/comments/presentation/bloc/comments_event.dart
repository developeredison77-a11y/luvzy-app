import 'package:equatable/equatable.dart';

import '../../../domain/entities/story_comment.dart';

sealed class CommentsEvent extends Equatable {
  const CommentsEvent();

  @override
  List<Object?> get props => [];
}

final class CommentsStarted extends CommentsEvent {
  const CommentsStarted(this.storyId);

  final int storyId;

  @override
  List<Object?> get props => [storyId];
}

final class CommentsRetried extends CommentsEvent {
  const CommentsRetried();
}

final class CommentsLoadMoreRequested extends CommentsEvent {
  const CommentsLoadMoreRequested();
}

/// Show the replies of [commentId] (all of them, page by page).
final class CommentRepliesRequested extends CommentsEvent {
  const CommentRepliesRequested(this.commentId);

  final int commentId;

  @override
  List<Object?> get props => [commentId];
}

/// Post [text] as a comment, or as a reply to [parentId].
final class CommentPostRequested extends CommentsEvent {
  const CommentPostRequested(this.text, {this.parentId});

  final String text;
  final int? parentId;

  @override
  List<Object?> get props => [text, parentId];
}

final class CommentDeleteRequested extends CommentsEvent {
  const CommentDeleteRequested(this.comment);

  final StoryComment comment;

  @override
  List<Object?> get props => [comment];
}
