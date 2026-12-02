import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/entities/story_comment.dart';
import '../../../domain/usecases/delete_story_comment.dart';
import '../../../domain/usecases/get_story_comments.dart';
import '../../../domain/usecases/post_story_comment.dart';
import '../../../domain/usecases/report_story_activity.dart';
import 'comments_event.dart';
import 'comments_state.dart';

/// Comments and replies of one story: list, post, delete. Comment likes do
/// not exist in the backend, so there are none.
class CommentsBloc extends Bloc<CommentsEvent, CommentsState> {
  CommentsBloc({
    required GetStoryComments getComments,
    required PostStoryComment postComment,
    required DeleteStoryComment deleteComment,
    required ReportStoryActivity reportActivity,
    String Function() newKey = uuidV4,
  }) : _getComments = getComments,
       _postComment = postComment,
       _deleteComment = deleteComment,
       _reportActivity = reportActivity,
       _newKey = newKey,
       super(const CommentsInitial()) {
    on<CommentsStarted>(_onStarted);
    on<CommentsRetried>(_onRetried);
    on<CommentsLoadMoreRequested>(_onLoadMore);
    on<CommentRepliesRequested>(_onReplies);
    on<CommentPostRequested>(_onPost);
    on<CommentDeleteRequested>(_onDelete);
  }

  final GetStoryComments _getComments;
  final PostStoryComment _postComment;
  final DeleteStoryComment _deleteComment;
  final ReportStoryActivity _reportActivity;
  final String Function() _newKey;

  int? _storyId;

  // A retry of the same draft reuses its key so the server never stores the
  // comment twice; a changed draft gets a new key.
  String? _draftKey;
  String? _draftBody;
  int? _draftParent;

  Future<void> _onStarted(CommentsStarted event, Emitter<CommentsState> emit) {
    _storyId = event.storyId;
    return _load(emit);
  }

  Future<void> _onRetried(CommentsRetried event, Emitter<CommentsState> emit) =>
      _load(emit);

  Future<void> _load(Emitter<CommentsState> emit) async {
    final id = _storyId;
    if (id == null) return;
    emit(const CommentsLoading());
    try {
      final page = await _getComments(id);
      emit(
        CommentsLoaded(
          items: page.items,
          replies: const {},
          currentPage: page.currentPage,
          lastPage: page.lastPage,
        ),
      );
    } on Failure catch (failure) {
      emit(CommentsFailure(failure));
    }
  }

  Future<void> _onLoadMore(
    CommentsLoadMoreRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final start = state;
    if (id == null ||
        start is! CommentsLoaded ||
        start.loadingMore ||
        !start.hasMore) {
      return;
    }
    emit(
      CommentsLoaded(
        items: start.items,
        replies: start.replies,
        currentPage: start.currentPage,
        lastPage: start.lastPage,
        loadingMore: true,
        posting: start.posting,
        loadingReplies: start.loadingReplies,
      ),
    );
    try {
      final page = await _getComments(id, page: start.currentPage + 1);
      final current = state;
      if (current is! CommentsLoaded) return;
      final known = {for (final item in current.items) item.id};
      emit(
        CommentsLoaded(
          items: [
            ...current.items,
            ...page.items.where((item) => !known.contains(item.id)),
          ],
          replies: current.replies,
          currentPage: page.currentPage,
          lastPage: page.lastPage,
          posting: current.posting,
          loadingReplies: current.loadingReplies,
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! CommentsLoaded) return;
      emit(
        CommentsActionFailed(
          CommentsLoaded(
            items: current.items,
            replies: current.replies,
            currentPage: current.currentPage,
            lastPage: current.lastPage,
            posting: current.posting,
            loadingReplies: current.loadingReplies,
          ),
          action: CommentsAction.loadMore,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onReplies(
    CommentRepliesRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final start = state;
    if (id == null ||
        start is! CommentsLoaded ||
        start.loadingReplies.contains(event.commentId)) {
      return;
    }
    emit(
      CommentsLoaded(
        items: start.items,
        replies: start.replies,
        currentPage: start.currentPage,
        lastPage: start.lastPage,
        loadingMore: start.loadingMore,
        posting: start.posting,
        loadingReplies: {...start.loadingReplies, event.commentId},
      ),
    );
    try {
      final replies = <StoryComment>[];
      var page = 1;
      while (true) {
        final result = await _getComments(
          id,
          commentId: event.commentId,
          page: page,
        );
        replies.addAll(result.items);
        if (!result.hasMore) break;
        page = result.currentPage + 1;
      }
      final current = state;
      if (current is! CommentsLoaded) return;
      emit(
        CommentsLoaded(
          items: current.items,
          replies: {...current.replies, event.commentId: replies},
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          loadingMore: current.loadingMore,
          posting: current.posting,
          loadingReplies: _without(current.loadingReplies, event.commentId),
        ),
      );
    } on Failure catch (failure) {
      final current = state;
      if (current is! CommentsLoaded) return;
      emit(
        CommentsActionFailed(
          CommentsLoaded(
            items: current.items,
            replies: current.replies,
            currentPage: current.currentPage,
            lastPage: current.lastPage,
            loadingMore: current.loadingMore,
            posting: current.posting,
            loadingReplies: _without(current.loadingReplies, event.commentId),
          ),
          action: CommentsAction.loadReplies,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onPost(
    CommentPostRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final start = state;
    final body = event.text.trim();
    final parentId = event.parentId;
    if (id == null ||
        start is! CommentsLoaded ||
        start.posting ||
        body.isEmpty) {
      return;
    }
    if (_draftBody != body || _draftParent != parentId) {
      _draftBody = body;
      _draftParent = parentId;
      _draftKey = _newKey();
    }
    emit(
      CommentsLoaded(
        items: start.items,
        replies: start.replies,
        currentPage: start.currentPage,
        lastPage: start.lastPage,
        loadingMore: start.loadingMore,
        posting: true,
        loadingReplies: start.loadingReplies,
      ),
    );
    try {
      final created = await _postComment(
        id,
        body,
        parentId: parentId,
        idempotencyKey: _draftKey!,
      );
      _draftKey = null;
      _draftBody = null;
      final current = state;
      if (current is! CommentsLoaded) return;
      final CommentsLoaded next;
      if (parentId == null) {
        next = CommentsLoaded(
          items: [created, ...current.items],
          replies: current.replies,
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          loadingMore: current.loadingMore,
          loadingReplies: current.loadingReplies,
        );
      } else {
        next = CommentsLoaded(
          items: [
            for (final item in current.items)
              item.id == parentId ? item.withReplyAdded() : item,
          ],
          replies: {
            ...current.replies,
            parentId: [...?current.replies[parentId], created],
          },
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          loadingMore: current.loadingMore,
          loadingReplies: current.loadingReplies,
        );
      }
      emit(CommentPosted(next));
      _reportActivity(StoryCommentsChanged(id, 1));
    } on Failure catch (failure) {
      // An answer from the server (validation, forbidden) means the draft
      // will not be accepted as it is; a lost connection or a server fault
      // keeps the key so a retry cannot store the comment twice.
      final status = failure.statusCode;
      if (status != null && status >= 400 && status < 500 && status != 429) {
        _draftKey = null;
        _draftBody = null;
      }
      final current = state;
      if (current is! CommentsLoaded) return;
      emit(
        CommentsActionFailed(
          CommentsLoaded(
            items: current.items,
            replies: current.replies,
            currentPage: current.currentPage,
            lastPage: current.lastPage,
            loadingMore: current.loadingMore,
            loadingReplies: current.loadingReplies,
          ),
          action: CommentsAction.post,
          failure: failure,
        ),
      );
    }
  }

  Future<void> _onDelete(
    CommentDeleteRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final start = state;
    if (id == null || start is! CommentsLoaded) return;
    final comment = event.comment;
    try {
      await _deleteComment(id, comment.id);
    } on Failure catch (failure) {
      final current = state;
      if (current is! CommentsLoaded) return;
      emit(
        CommentsActionFailed(
          current,
          action: CommentsAction.delete,
          failure: failure,
        ),
      );
      return;
    }
    final current = state;
    if (current is! CommentsLoaded) return;
    final parent = comment.parentId;
    // A comment goes with its replies.
    final removed = parent == null ? 1 + comment.replyCount : 1;
    if (parent == null) {
      emit(
        CommentsLoaded(
          items: [
            for (final item in current.items)
              if (item.id != comment.id) item,
          ],
          replies: {
            for (final entry in current.replies.entries)
              if (entry.key != comment.id) entry.key: entry.value,
          },
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          loadingMore: current.loadingMore,
          posting: current.posting,
          loadingReplies: current.loadingReplies,
        ),
      );
    } else {
      emit(
        CommentsLoaded(
          items: [
            for (final item in current.items)
              item.id == parent ? item.withReplyRemoved() : item,
          ],
          replies: {
            ...current.replies,
            parent: [
              for (final reply
                  in current.replies[parent] ?? const <StoryComment>[])
                if (reply.id != comment.id) reply,
            ],
          },
          currentPage: current.currentPage,
          lastPage: current.lastPage,
          loadingMore: current.loadingMore,
          posting: current.posting,
          loadingReplies: current.loadingReplies,
        ),
      );
    }
    _reportActivity(StoryCommentsChanged(id, -removed));
  }

  static Set<int> _without(Set<int> ids, int id) => {
    for (final item in ids)
      if (item != id) item,
  };
}
