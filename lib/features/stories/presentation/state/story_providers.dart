import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/uuid.dart';
import '../../../session/session_controller.dart';
import '../../data/story_models.dart';
import '../../data/story_repository.dart';

const Object _keep = Object();

String _messageOf(Object error) => error is CustomerApiException
    ? error.message
    : 'Something went wrong. Please try again.';

final storySettingsProvider = FutureProvider.autoDispose<StorySettings>((ref) {
  final signedIn = ref.watch(
    sessionControllerProvider.select((session) => session.isAuthenticated),
  );
  if (!signedIn) return const StorySettings();
  return ref.watch(storyRepositoryProvider).settings();
});

@immutable
class StoriesState {
  const StoriesState({
    this.feed = const [],
    this.mine = const [],
    this.nextCursor,
    this.loadingMore = false,
    this.uploading = false,
    this.feedError,
  });
  final List<Story> feed;
  final List<Story> mine;
  final String? nextCursor;
  final bool loadingMore;
  final bool uploading;

  /// Why the community feed could not be loaded (the member's own stories can
  /// still be shown).
  final String? feedError;

  bool get hasMore => nextCursor != null;

  /// Other members' stories grouped by author in play order. Followed members
  /// come first; the server already puts unseen stories before seen ones.
  List<StoryGroup> get groups {
    final byAuthor = <int, List<Story>>{};
    for (final story in feed) {
      if (story.isMine) continue;
      byAuthor.putIfAbsent(story.author.id, () => []).add(story);
    }
    final groups = [
      for (final stories in byAuthor.values)
        StoryGroup(author: stories.first.author, stories: stories),
    ];
    final followed = groups.where((g) => g.following);
    final others = groups.where((g) => !g.following);
    return [...followed, ...others];
  }

  /// The member's own stories that are still visible or awaiting review.
  List<Story> get ownLive => mine
      .where(
        (story) =>
            story.status == StoryStatus.approved ||
            story.status == StoryStatus.pending,
      )
      .toList(growable: false);

  StoriesState copyWith({
    List<Story>? feed,
    List<Story>? mine,
    Object? nextCursor = _keep,
    bool? loadingMore,
    bool? uploading,
    Object? feedError = _keep,
  }) => StoriesState(
    feed: feed ?? this.feed,
    mine: mine ?? this.mine,
    nextCursor: identical(nextCursor, _keep)
        ? this.nextCursor
        : nextCursor as String?,
    loadingMore: loadingMore ?? this.loadingMore,
    uploading: uploading ?? this.uploading,
    feedError: identical(feedError, _keep)
        ? this.feedError
        : feedError as String?,
  );
}

final storiesProvider =
    AsyncNotifierProvider.autoDispose<StoriesNotifier, StoriesState>(
      StoriesNotifier.new,
    );

class StoriesNotifier extends AutoDisposeAsyncNotifier<StoriesState> {
  StoryRepository get _repo => ref.read(storyRepositoryProvider);

  @override
  Future<StoriesState> build() async {
    final signedIn = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    if (!signedIn) return const StoriesState();
    return _fetch();
  }

  Future<StoriesState> _fetch() async {
    final results = await Future.wait<Object?>([
      _repo
          .feed()
          .then<Object?>((page) => page)
          .catchError((Object error) => error),
      _repo
          .mine()
          .then<Object?>((stories) => stories)
          .catchError((Object error) => error),
    ]);
    final feed = results[0];
    final mine = results[1];
    // The feed and the member's own stories fail independently (the feed
    // answers 403/404 while stories are off or the profile is incomplete).
    if (feed is CustomerApiException && mine is CustomerApiException) {
      // 403/404 mean stories are off or the profile is incomplete: say so.
      // Anything else (offline, server error) is a failure worth a retry.
      if (feed.statusCode == 403 || feed.statusCode == 404) {
        return StoriesState(feedError: _feedMessage(feed));
      }
      throw feed;
    }
    return StoriesState(
      feed: feed is StoriesPage ? feed.items : const [],
      nextCursor: feed is StoriesPage ? feed.nextCursor : null,
      mine: mine is List<Story> ? mine : const [],
      feedError: feed is CustomerApiException ? _feedMessage(feed) : null,
    );
  }

  String _feedMessage(CustomerApiException error) {
    if (error.statusCode == 403) {
      return 'Complete your profile (date of birth and city) to see and share stories.';
    }
    return error.message;
  }

  Future<void> reload() async {
    state = await AsyncValue.guard(_fetch);
  }

  Future<void> loadMore() async {
    final current = state.valueOrNull;
    final cursor = current?.nextCursor;
    if (current == null || cursor == null || current.loadingMore) return;
    state = AsyncData(current.copyWith(loadingMore: true));
    try {
      final page = await _repo.feed(cursor: cursor);
      final latest = state.valueOrNull ?? current;
      final known = {for (final story in latest.feed) story.id};
      state = AsyncData(
        latest.copyWith(
          feed: [
            ...latest.feed,
            ...page.items.where((story) => !known.contains(story.id)),
          ],
          nextCursor: page.nextCursor,
          loadingMore: false,
        ),
      );
    } on CustomerApiException {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.copyWith(loadingMore: false, nextCursor: null));
    }
  }

  /// Uploads a story; throws [CustomerApiException] with the server's reason.
  Future<StoryUploadResult> upload(
    ApiUpload media, {
    String caption = '',
  }) async {
    final before = state.valueOrNull ?? const StoriesState();
    state = AsyncData(before.copyWith(uploading: true));
    try {
      final result = await _repo.upload(media, caption: caption);
      final mine = await _repo.mine().catchError((_) => before.mine);
      final latest = state.valueOrNull ?? before;
      state = AsyncData(latest.copyWith(mine: mine, uploading: false));
      return result;
    } catch (_) {
      final latest = state.valueOrNull ?? before;
      state = AsyncData(latest.copyWith(uploading: false));
      rethrow;
    }
  }

  Future<String?> delete(Story story) async {
    try {
      await _repo.delete(story.id);
      final latest = state.valueOrNull;
      if (latest != null) {
        state = AsyncData(
          latest.copyWith(
            mine: latest.mine.where((s) => s.id != story.id).toList(),
            feed: latest.feed.where((s) => s.id != story.id).toList(),
          ),
        );
      }
      return null;
    } catch (error) {
      return _messageOf(error);
    }
  }

  /// Records a view (fire and forget) and marks the story seen locally.
  void markViewed(Story story) {
    if (story.isMine) return;
    _patch(story.id, (s) => s.copyWith(viewed: true));
    if (story.viewed) return;
    unawaited(
      _repo.markViewed(story.id).catchError((Object _) {
        // A missed view only means the ring stays highlighted next time.
      }),
    );
  }

  /// Sets or clears the member's reaction. Returns an error message or null.
  Future<String?> react(Story story, String? reaction) async {
    final previous = story.reaction;
    _patch(story.id, (s) => s.copyWith(reaction: reaction));
    try {
      final count = await _repo.react(story.id, reaction);
      _patch(story.id, (s) => s.copyWith(reactionCount: count));
      return null;
    } catch (error) {
      _patch(story.id, (s) => s.copyWith(reaction: previous));
      return _messageOf(error);
    }
  }

  void adjustCommentCount(int storyId, int delta) => _patch(
    storyId,
    (s) => s.copyWith(commentCount: (s.commentCount + delta).clamp(0, 1 << 30)),
  );

  void _patch(int id, Story Function(Story) change) {
    final latest = state.valueOrNull;
    if (latest == null) return;
    Story apply(Story story) => story.id == id ? change(story) : story;
    state = AsyncData(
      latest.copyWith(
        feed: latest.feed.map(apply).toList(),
        mine: latest.mine.map(apply).toList(),
      ),
    );
  }
}

// ------------------------------------------------------------ comments ----

@immutable
class CommentsState {
  const CommentsState({
    this.items = const [],
    this.replies = const {},
    this.currentPage = 0,
    this.lastPage = 1,
    this.loading = true,
    this.loadingMore = false,
    this.posting = false,
    this.error,
  });
  final List<StoryComment> items;

  /// Loaded replies by parent comment id.
  final Map<int, List<StoryComment>> replies;
  final int currentPage;
  final int lastPage;
  final bool loading;
  final bool loadingMore;
  final bool posting;
  final String? error;
  bool get hasMore => currentPage < lastPage;

  CommentsState copyWith({
    List<StoryComment>? items,
    Map<int, List<StoryComment>>? replies,
    int? currentPage,
    int? lastPage,
    bool? loading,
    bool? loadingMore,
    bool? posting,
    Object? error = _keep,
  }) => CommentsState(
    items: items ?? this.items,
    replies: replies ?? this.replies,
    currentPage: currentPage ?? this.currentPage,
    lastPage: lastPage ?? this.lastPage,
    loading: loading ?? this.loading,
    loadingMore: loadingMore ?? this.loadingMore,
    posting: posting ?? this.posting,
    error: identical(error, _keep) ? this.error : error as String?,
  );
}

final storyCommentsProvider = NotifierProvider.autoDispose
    .family<StoryCommentsController, CommentsState, int>(
      StoryCommentsController.new,
    );

class StoryCommentsController
    extends AutoDisposeFamilyNotifier<CommentsState, int> {
  String? _draftKey;
  String? _draftBody;
  int? _draftParent;

  StoryRepository get _repo => ref.read(storyRepositoryProvider);

  @override
  CommentsState build(int arg) {
    unawaited(Future<void>.microtask(load));
    return const CommentsState();
  }

  Future<void> load() async {
    state = state.copyWith(loading: true, error: null);
    try {
      final page = await _repo.comments(arg);
      state = state.copyWith(
        items: page.items,
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        loading: false,
      );
    } on CustomerApiException catch (error) {
      state = state.copyWith(loading: false, error: error.message);
    }
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true, error: null);
    try {
      final page = await _repo.comments(arg, page: state.currentPage + 1);
      final known = {for (final item in state.items) item.id};
      state = state.copyWith(
        items: [
          ...state.items,
          ...page.items.where((item) => !known.contains(item.id)),
        ],
        currentPage: page.currentPage,
        lastPage: page.lastPage,
        loadingMore: false,
      );
    } on CustomerApiException catch (error) {
      state = state.copyWith(loadingMore: false, error: error.message);
    }
  }

  Future<void> loadReplies(int commentId) async {
    try {
      final page = await _repo.replies(arg, commentId);
      state = state.copyWith(
        replies: {...state.replies, commentId: page.items},
      );
    } on CustomerApiException catch (error) {
      state = state.copyWith(error: error.message);
    }
  }

  /// Posts a comment, or a reply when [parentId] is set. Returns the server's
  /// message on failure, null on success.
  Future<String?> post(String text, {int? parentId}) async {
    final body = text.trim();
    if (body.isEmpty || state.posting) return null;
    if (_draftBody != body || _draftParent != parentId) {
      _draftBody = body;
      _draftParent = parentId;
      _draftKey = uuidV4();
    }
    state = state.copyWith(posting: true, error: null);
    try {
      final created = parentId == null
          ? await _repo.addComment(arg, body, idempotencyKey: _draftKey!)
          : await _repo.addReply(
              arg,
              parentId,
              body,
              idempotencyKey: _draftKey!,
            );
      _draftKey = null;
      _draftBody = null;
      if (parentId == null) {
        state = state.copyWith(
          items: [created, ...state.items],
          posting: false,
        );
      } else {
        final existing = state.replies[parentId] ?? const [];
        state = state.copyWith(
          replies: {
            ...state.replies,
            parentId: [...existing, created],
          },
          items: [
            for (final item in state.items)
              item.id == parentId
                  ? StoryComment(
                      id: item.id,
                      body: item.body,
                      authorId: item.authorId,
                      authorName: item.authorName,
                      canDelete: item.canDelete,
                      createdAt: item.createdAt,
                      replyCount: item.replyCount + 1,
                    )
                  : item,
          ],
          posting: false,
        );
      }
      ref.read(storiesProvider.notifier).adjustCommentCount(arg, 1);
      return null;
    } on CustomerApiException catch (error) {
      if (error.fromApi) {
        _draftKey = null;
        _draftBody = null;
      }
      state = state.copyWith(posting: false);
      return error.fieldErrors['body']?.first ?? error.message;
    }
  }

  Future<String?> delete(StoryComment comment) async {
    try {
      await _repo.deleteComment(arg, comment.id);
      final parent = comment.parentId;
      if (parent == null) {
        state = state.copyWith(
          items: state.items.where((item) => item.id != comment.id).toList(),
        );
      } else {
        state = state.copyWith(
          replies: {
            ...state.replies,
            parent: (state.replies[parent] ?? const [])
                .where((item) => item.id != comment.id)
                .toList(),
          },
        );
      }
      ref.read(storiesProvider.notifier).adjustCommentCount(arg, -1);
      return null;
    } catch (error) {
      return _messageOf(error);
    }
  }
}
