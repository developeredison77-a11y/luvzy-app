import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/story_activity.dart';
import '../../../domain/entities/story_comment.dart';
import '../../../domain/usecases/delete_story_comment.dart';
import '../../../domain/usecases/get_story_comments.dart';
import '../../../domain/usecases/post_story_comment.dart';
import '../../../domain/usecases/report_story_activity.dart';
import 'comments_event.dart';
import 'comments_state.dart';

/// Reply thread of one comment: the pages from the server plus the replies
/// the member posted since, which sit after them (oldest first).
///
/// A thread opened by posting a reply to an unopened thread starts with
/// [loaded] false: it shows that reply at once while the first page of older
/// replies is fetched.
class _Thread {
  _Thread()
    : pages = Paginator<StoryComment, int>(
        keyOf: (reply) => reply.id,
        perPage: CommentsBloc.perPage,
      );

  final Paginator<StoryComment, int> pages;
  final List<StoryComment> mine = [];

  /// Whether the first page of replies has arrived.
  bool loaded = true;

  /// Why the first page failed while [loaded] is false.
  Failure? firstFailure;

  ReplyThread snapshot({required bool loadingFirst}) {
    final known = {for (final reply in pages.items) reply.id};
    return ReplyThread(
      items: [
        ...pages.items,
        for (final reply in mine)
          if (!known.contains(reply.id)) reply,
      ],
      hasMore: !loaded || pages.hasMore,
      loadingMore: pages.loadingMore || (!loaded && loadingFirst),
      failure: firstFailure ?? pages.failure as Failure?,
    );
  }
}

/// Comments and replies of one story: list, post, delete. Comment likes do
/// not exist in the backend, so there are none.
///
/// Comments (newest first) and each opened reply thread page in with a
/// [Paginator]; the page asks for the next one as its end comes into view.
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
    on<CommentRepliesMoreRequested>(_onMoreReplies);
    on<CommentPostRequested>(_onPost);
    on<CommentDeleteRequested>(_onDelete);
  }

  /// Page size of the comments and replies endpoints.
  static const perPage = 20;

  final GetStoryComments _getComments;
  final PostStoryComment _postComment;
  final DeleteStoryComment _deleteComment;
  final ReportStoryActivity _reportActivity;
  final String Function() _newKey;

  final Paginator<StoryComment, int> _comments = Paginator<StoryComment, int>(
    keyOf: (comment) => comment.id,
    perPage: perPage,
  );
  final Map<int, _Thread> _threads = {};
  final Set<int> _loadingReplies = {};
  bool _posting = false;

  int? _storyId;

  // A retry of the same draft reuses its key so the server never stores the
  // comment twice; a changed draft gets a new key.
  String? _draftKey;
  String? _draftBody;
  int? _draftParent;

  CommentsLoaded _snapshot() => CommentsLoaded(
    items: _comments.items,
    replies: {
      for (final entry in _threads.entries)
        entry.key: entry.value.snapshot(
          loadingFirst: _loadingReplies.contains(entry.key),
        ),
    },
    hasMore: _comments.hasMore,
    loadingMore: _comments.loadingMore,
    loadMoreFailure: _comments.failure as Failure?,
    posting: _posting,
    loadingReplies: {..._loadingReplies},
  );

  Future<void> _onStarted(CommentsStarted event, Emitter<CommentsState> emit) {
    _storyId = event.storyId;
    return _load(emit);
  }

  Future<void> _onRetried(CommentsRetried event, Emitter<CommentsState> emit) =>
      _load(emit);

  Future<void> _load(Emitter<CommentsState> emit) async {
    final id = _storyId;
    if (id == null) return;
    final generation = _comments.reset();
    _threads.clear();
    _loadingReplies.clear();
    _posting = false;
    emit(const CommentsLoading());
    try {
      final page = await _getComments(id);
      if (!_comments.applyFirst(generation, page)) return;
      emit(_snapshot());
    } on Failure catch (failure) {
      if (generation != _comments.generation) return;
      emit(CommentsFailure(failure));
    }
  }

  Future<void> _onLoadMore(
    CommentsLoadMoreRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    if (id == null || state is! CommentsLoaded) return;
    final request = _comments.beginNext(retry: event.retry);
    if (request == null) return;
    emit(_snapshot());
    try {
      final page = await _getComments(id, page: request.page);
      if (!_comments.completeNext(request, page)) return;
      emit(_snapshot());
    } on Failure catch (failure) {
      if (!_comments.failNext(request, failure)) return;
      emit(_snapshot());
    }
  }

  /// First page of the replies of one comment.
  Future<void> _onReplies(
    CommentRepliesRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final commentId = event.commentId;
    if (id == null ||
        state is! CommentsLoaded ||
        _loadingReplies.contains(commentId) ||
        (_threads[commentId]?.loaded ?? false)) {
      return;
    }
    final generation = _comments.generation;
    _threads[commentId]?.firstFailure = null;
    _loadingReplies.add(commentId);
    emit(_snapshot());
    try {
      final page = await _getComments(id, commentId: commentId, page: 1);
      if (generation != _comments.generation) return;
      final thread = _threads[commentId] ?? _Thread();
      thread.pages.applyFirst(thread.pages.reset(), page);
      thread.loaded = true;
      _threads[commentId] = thread;
      _loadingReplies.remove(commentId);
      emit(_snapshot());
    } on Failure catch (failure) {
      if (generation != _comments.generation) return;
      _loadingReplies.remove(commentId);
      final pending = _threads[commentId];
      if (pending != null) {
        // The posted reply is on screen; the failure shows under it.
        pending.firstFailure = failure;
        emit(_snapshot());
        return;
      }
      emit(
        CommentsActionFailed(
          _snapshot(),
          action: CommentsAction.loadReplies,
          failure: failure,
        ),
      );
    }
  }

  /// Next page of an opened reply thread.
  Future<void> _onMoreReplies(
    CommentRepliesMoreRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final commentId = event.commentId;
    final thread = _threads[commentId];
    if (id == null || thread == null || state is! CommentsLoaded) return;
    if (!thread.loaded) {
      if (thread.firstFailure != null && !event.retry) return;
      return _onReplies(CommentRepliesRequested(commentId), emit);
    }
    final request = thread.pages.beginNext(retry: event.retry);
    if (request == null) return;
    emit(_snapshot());
    try {
      final page = await _getComments(
        id,
        commentId: commentId,
        page: request.page,
      );
      if (_threads[commentId] != thread ||
          !thread.pages.completeNext(request, page)) {
        return;
      }
      emit(_snapshot());
    } on Failure catch (failure) {
      if (_threads[commentId] != thread ||
          !thread.pages.failNext(request, failure)) {
        return;
      }
      emit(_snapshot());
    }
  }

  Future<void> _onPost(
    CommentPostRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final id = _storyId;
    final body = event.text.trim();
    final parentId = event.parentId;
    if (id == null || state is! CommentsLoaded || _posting || body.isEmpty) {
      return;
    }
    if (_draftBody != body || _draftParent != parentId) {
      _draftBody = body;
      _draftParent = parentId;
      _draftKey = _newKey();
    }
    final generation = _comments.generation;
    _posting = true;
    emit(_snapshot());
    try {
      final created = await _postComment(
        id,
        body,
        parentId: parentId,
        idempotencyKey: _draftKey!,
      );
      _draftKey = null;
      _draftBody = null;
      _posting = false;
      if (generation != _comments.generation) return;
      var openFirstPage = false;
      if (parentId == null) {
        _comments.prepend(created);
      } else {
        final before = _comments.items.where((item) => item.id == parentId);
        final older = before.isNotEmpty && before.first.replyCount > 0;
        _comments.patchWhere(
          (item) => item.id == parentId,
          (item) => item.withReplyAdded(),
        );
        // An unopened thread opens with the new reply at its end; older
        // replies come in with the first page and the dedupe keeps one copy.
        var thread = _threads[parentId];
        if (thread == null) {
          thread = _Thread();
          if (older) {
            thread.loaded = false;
            openFirstPage = true;
          } else {
            thread.pages.applyFirst(
              thread.pages.reset(),
              const CommentsPage(items: [], currentPage: 1, lastPage: 1),
            );
          }
          _threads[parentId] = thread;
        }
        thread.mine.add(created);
      }
      emit(CommentPosted(_snapshot()));
      if (openFirstPage) add(CommentRepliesRequested(parentId!));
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
      _posting = false;
      if (generation != _comments.generation) return;
      emit(
        CommentsActionFailed(
          _snapshot(),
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
    if (id == null || state is! CommentsLoaded) return;
    final comment = event.comment;
    final generation = _comments.generation;
    try {
      await _deleteComment(id, comment.id);
    } on Failure catch (failure) {
      if (generation != _comments.generation) return;
      emit(
        CommentsActionFailed(
          _snapshot(),
          action: CommentsAction.delete,
          failure: failure,
        ),
      );
      return;
    }
    if (generation != _comments.generation) return;
    final parent = comment.parentId;
    // A comment goes with its replies.
    final removed = parent == null ? 1 + comment.replyCount : 1;
    if (parent == null) {
      _comments.removeWhere((item) => item.id == comment.id);
      _threads.remove(comment.id);
      _loadingReplies.remove(comment.id);
    } else {
      _comments.patchWhere(
        (item) => item.id == parent,
        (item) => item.withReplyRemoved(),
      );
      final thread = _threads[parent];
      if (thread != null) {
        thread.pages.removeWhere((reply) => reply.id == comment.id);
        thread.mine.removeWhere((reply) => reply.id == comment.id);
      }
    }
    emit(CommentDeleted(_snapshot()));
    _reportActivity(StoryCommentsChanged(id, -removed));
  }
}
