import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

class StoryComment extends Equatable {
  const StoryComment({
    required this.id,
    required this.body,
    required this.authorId,
    required this.authorName,
    required this.canDelete,
    this.parentId,
    this.createdAt,
    this.replyCount = 0,
    this.authorPhotoUrl,
  });

  final int id;
  final int? parentId;
  final String body;
  final DateTime? createdAt;

  /// The signed-in member wrote it.
  final bool canDelete;
  final int replyCount;
  final int authorId;
  final String authorName;
  final String? authorPhotoUrl;

  /// The same comment after a reply was added.
  StoryComment withReplyAdded() => StoryComment(
    id: id,
    parentId: parentId,
    body: body,
    createdAt: createdAt,
    canDelete: canDelete,
    replyCount: replyCount + 1,
    authorId: authorId,
    authorName: authorName,
    authorPhotoUrl: authorPhotoUrl,
  );

  /// The same comment after a reply was removed.
  StoryComment withReplyRemoved() => StoryComment(
    id: id,
    parentId: parentId,
    body: body,
    createdAt: createdAt,
    canDelete: canDelete,
    replyCount: replyCount > 0 ? replyCount - 1 : 0,
    authorId: authorId,
    authorName: authorName,
    authorPhotoUrl: authorPhotoUrl,
  );

  @override
  List<Object?> get props => [
    id,
    parentId,
    body,
    createdAt,
    canDelete,
    replyCount,
    authorId,
    authorName,
    authorPhotoUrl,
  ];
}

/// One page of comments or replies.
class CommentsPage extends Equatable implements Paged<StoryComment> {
  const CommentsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });

  @override
  final List<StoryComment> items;
  @override
  final int currentPage;
  @override
  final int lastPage;

  /// The comments endpoints do not report a total.
  @override
  int? get total => null;

  bool get hasMore => currentPage < lastPage;

  @override
  List<Object?> get props => [items, currentPage, lastPage];
}
