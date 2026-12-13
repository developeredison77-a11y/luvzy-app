// Port of the StoryCommentsController scenarios of test/stories_test.dart
// (load, replies, retry-safe post, reply, delete, body validation message).
import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_bloc.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_event.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_state.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_activity.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late CommentsBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    bloc = stories.commentsBloc();
  });
  tearDown(() async {
    await bloc.close();
    await stories.dispose();
    await kit.dispose();
  });

  void replyComments({
    List<Map<String, Object?>>? items,
    int page = 1,
    int last = 1,
  }) => kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
    'data': {
      'data': items ?? [commentJson(5, 'Nice', replies: 1)],
      'current_page': page,
      'last_page': last,
    },
  });

  Future<CommentsLoaded> open() async {
    final loaded = bloc.stream.firstWhere((s) => s is CommentsLoaded);
    bloc.add(const CommentsStarted(11));
    return await loaded as CommentsLoaded;
  }

  Future<CommentsState> after(
    CommentsEvent event,
    bool Function(CommentsState) test,
  ) {
    final next = bloc.stream.firstWhere(test);
    bloc.add(event);
    return next;
  }

  test('loads, posts with a retry-safe key, replies and deletes', () async {
    replyComments();
    kit.adapter.reply('GET', '/home/stories/11/comments/5/replies', 200, {
      'data': {
        'data': [commentJson(6, 'Thanks', parent: 5)],
        'current_page': 1,
        'last_page': 1,
      },
    });
    final first = await open();
    expect(first.items.single.body, 'Nice');

    final withReplies =
        await after(
              const CommentRepliesRequested(5),
              (s) => s is CommentsLoaded && s.replies.containsKey(5),
            )
            as CommentsLoaded;
    expect(withReplies.replies[5]!.items.single.body, 'Thanks');

    var attempts = 0;
    kit.adapter.on('POST', '/home/stories/11/comments', (request) {
      attempts++;
      if (attempts == 1) throw const SocketException('offline');
      return FakeResponse.json(201, {
        'data': commentJson(7, 'Lovely', mine: true),
      });
    });
    final offline =
        await after(
              const CommentPostRequested('Lovely'),
              (s) => s is CommentsActionFailed,
            )
            as CommentsActionFailed;
    expect(offline.action, CommentsAction.post);
    expect(offline.failure.isConnectionFailure, isTrue);
    expect(
      appText.failureMessage(offline.failure),
      contains('Could not reach'),
    );

    final posted =
        await after(
              const CommentPostRequested('Lovely'),
              (s) => s is CommentPosted,
            )
            as CommentPosted;
    final keys = kit.adapter
        .sent('POST', '/home/stories/11/comments')
        .map((r) => r.json['idempotency_key'])
        .toList();
    expect(keys, hasLength(2));
    expect(keys[0], keys[1]);
    expect(posted.items.first.id, 7);

    kit.adapter.reply('POST', '/home/stories/11/comments/5/replies', 201, {
      'data': commentJson(8, 'Same!', parent: 5, mine: true),
    });
    final reply =
        await after(
              const CommentPostRequested('Same!', parentId: 5),
              (s) => s is CommentPosted && s.replies[5]?.items.length == 2,
            )
            as CommentPosted;
    expect(reply.replies[5]!.items.map((c) => c.id), [6, 8]);
    expect(reply.items.firstWhere((c) => c.id == 5).replyCount, 2);

    kit.adapter.reply('DELETE', '/home/stories/11/comments/7', 200, {
      'message': 'Comment deleted.',
    });
    final activity = stories.repository.watchActivity().first;
    final deleted =
        await after(
              CommentDeleteRequested(reply.items.first),
              (s) => s is CommentsLoaded && !s.items.any((c) => c.id == 7),
            )
            as CommentsLoaded;
    expect(deleted.items.single.id, 5);
    expect(await activity, const StoryCommentsChanged(11, -1));
  });

  test('a changed draft gets a new key', () async {
    replyComments();
    await open();
    kit.adapter.reply('POST', '/home/stories/11/comments', 500, {
      'message': 'Boom.',
    });
    await after(
      const CommentPostRequested('One'),
      (s) => s is CommentsActionFailed,
    );
    await after(
      const CommentPostRequested('Two'),
      (s) => s is CommentsActionFailed,
    );
    final keys = kit.adapter
        .sent('POST', '/home/stories/11/comments')
        .map((r) => r.json['idempotency_key'])
        .toList();
    expect(keys[0], isNot(keys[1]));
  });

  test('shows the body validation message from the server', () async {
    replyComments(items: []);
    kit.adapter.reply('POST', '/home/stories/11/comments', 422, {
      'message': 'The body field is required.',
      'errors': {
        'body': ['Comment text is required.'],
      },
    });
    await open();
    final failed =
        await after(
              const CommentPostRequested('<b></b>'),
              (s) => s is CommentsActionFailed,
            )
            as CommentsActionFailed;
    expect(failed.failure.kind, FailureKind.validation);
    expect(failed.failure.fieldError('body'), 'Comment text is required.');
  });

  test('empty text is not posted', () async {
    replyComments();
    await open();
    bloc.add(const CommentPostRequested('   '));
    await Future<void>.delayed(Duration.zero);
    expect(kit.adapter.sent('POST', '/home/stories/11/comments'), isEmpty);
  });

  test('loads more pages without duplicates', () async {
    replyComments(last: 2);
    final first = await open();
    expect(first.hasMore, isTrue);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice', replies: 1), commentJson(4, 'Older')],
        'current_page': 2,
        'last_page': 2,
      },
    });
    final more =
        await after(
              const CommentsLoadMoreRequested(),
              (s) =>
                  s is CommentsLoaded && s.items.length == 2 && !s.loadingMore,
            )
            as CommentsLoaded;
    expect(more.items.map((c) => c.id), [5, 4]);
    expect(more.hasMore, isFalse);
  });

  test('a failed first load can retry', () async {
    kit.adapter.reply('GET', '/home/stories/11/comments', 500, {
      'message': 'Boom.',
    });
    final failed = bloc.stream.firstWhere((s) => s is CommentsFailure);
    bloc.add(const CommentsStarted(11));
    expect((await failed as CommentsFailure).failure.serverMessage, 'Boom.');
    replyComments();
    final loaded = bloc.stream.firstWhere((s) => s is CommentsLoaded);
    bloc.add(const CommentsRetried());
    expect(await loaded, isA<CommentsLoaded>());
  });

  test('posting reports the change to the story counters', () async {
    replyComments();
    await open();
    kit.adapter.reply('POST', '/home/stories/11/comments', 201, {
      'data': commentJson(7, 'Lovely', mine: true),
    });
    final activity = stories.repository.watchActivity().first;
    await after(
      const CommentPostRequested('Lovely'),
      (s) => s is CommentPosted,
    );
    expect(await activity, const StoryCommentsChanged(11, 1));
  });

  List<Map<String, Object?>> commentsOf(int from, int count) => [
    for (var i = 0; i < count; i++) commentJson(from - i, 'c${from - i}'),
  ];

  /// Serves comment pages of 20 (ids 100 down to 1, 5 pages) and records the
  /// requested page numbers. A [gate] holds every answer until completed.
  List<int> servePages({Completer<void>? gate, Set<int> failing = const {}}) {
    final asked = <int>[];
    kit.adapter.on('GET', '/home/stories/11/comments', (request) async {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      asked.add(page);
      if (gate != null && page > 1) await gate.future;
      if (failing.contains(page)) {
        return FakeResponse.json(500, {'message': 'x'});
      }
      return FakeResponse.json(200, {
        'data': {
          'data': commentsOf(100 - (page - 1) * 20, 20),
          'current_page': page,
          'last_page': 5,
        },
      });
    });
    return asked;
  }

  test('rapid load-more asks send one request for the next page', () async {
    final gate = Completer<void>();
    final asked = servePages(gate: gate);
    await open();
    for (var i = 0; i < 5; i++) {
      bloc.add(const CommentsLoadMoreRequested());
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(asked, [1, 2]);
    final done = bloc.stream.firstWhere(
      (s) => s is CommentsLoaded && s.items.length == 40 && !s.loadingMore,
    );
    gate.complete();
    final loaded = await done as CommentsLoaded;
    expect({for (final c in loaded.items) c.id}, hasLength(40));
    expect(loaded.hasMore, isTrue);
  });

  test('a failed page shows inline and retry appends it', () async {
    final asked = servePages(failing: {2});
    await open();
    final failed =
        await after(
              const CommentsLoadMoreRequested(),
              (s) => s is CommentsLoaded && s.loadMoreFailure != null,
            )
            as CommentsLoaded;
    expect(failed.items, hasLength(20));
    expect(failed.loadingMore, isFalse);
    // No toast state and no automatic retry while the failure shows.
    bloc.add(const CommentsLoadMoreRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(asked, [1, 2]);
    servePages();
    final retried =
        await after(
              const CommentsLoadMoreRequested(retry: true),
              (s) => s is CommentsLoaded && s.items.length == 40,
            )
            as CommentsLoaded;
    expect(retried.loadMoreFailure, isNull);
  });

  test('stops at the last page', () async {
    final asked = servePages();
    await open();
    for (var page = 2; page <= 5; page++) {
      await after(
        const CommentsLoadMoreRequested(),
        (s) => s is CommentsLoaded && s.items.length == page * 20,
      );
    }
    bloc.add(const CommentsLoadMoreRequested());
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(asked, [1, 2, 3, 4, 5]);
    expect((bloc.state as CommentsLoaded).hasMore, isFalse);
  });

  test('replies page one at a time, per comment, without duplicates', () async {
    replyComments(items: [commentJson(5, 'Nice', replies: 30)]);
    final asked = <int>[];
    kit.adapter.on('GET', '/home/stories/11/comments/5/replies', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      asked.add(page);
      return FakeResponse.json(200, {
        'data': {
          'data': page == 1
              ? [
                  for (var i = 1; i <= 20; i++)
                    commentJson(200 + i, 'r$i', parent: 5),
                ]
              : [
                  for (var i = 20; i <= 30; i++)
                    commentJson(200 + i, 'r$i', parent: 5),
                ],
          'current_page': page,
          'last_page': 2,
        },
      });
    });
    await open();
    bloc.add(const CommentRepliesRequested(5));
    bloc.add(const CommentRepliesRequested(5));
    final first =
        await bloc.stream.firstWhere(
              (s) => s is CommentsLoaded && s.replies.containsKey(5),
            )
            as CommentsLoaded;
    expect(asked, [1]);
    expect(first.replies[5]!.items, hasLength(20));
    expect(first.replies[5]!.hasMore, isTrue);

    final more =
        await after(
              const CommentRepliesMoreRequested(5),
              (s) => s is CommentsLoaded && s.replies[5]!.items.length == 30,
            )
            as CommentsLoaded;
    expect(asked, [1, 2]);
    expect(more.replies[5]!.hasMore, isFalse);
    expect(more.replies[5]!.items.last.id, 230);
    bloc.add(const CommentRepliesMoreRequested(5));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(asked, [1, 2]);
  });

  test('a failed reply page keeps loaded replies and retries', () async {
    replyComments(items: [commentJson(5, 'Nice', replies: 30)]);
    var fail = true;
    kit.adapter.on('GET', '/home/stories/11/comments/5/replies', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      if (page == 2 && fail) return FakeResponse.json(500, {'message': 'x'});
      return FakeResponse.json(200, {
        'data': {
          'data': [commentJson(page == 1 ? 6 : 7, 'r$page', parent: 5)],
          'current_page': page,
          'last_page': 2,
        },
      });
    });
    await open();
    await after(
      const CommentRepliesRequested(5),
      (s) => s is CommentsLoaded && s.replies.containsKey(5),
    );
    final failed =
        await after(
              const CommentRepliesMoreRequested(5),
              (s) => s is CommentsLoaded && s.replies[5]?.failure != null,
            )
            as CommentsLoaded;
    expect(failed.replies[5]!.items.map((c) => c.id), [6]);
    fail = false;
    final retried =
        await after(
              const CommentRepliesMoreRequested(5, retry: true),
              (s) => s is CommentsLoaded && s.replies[5]!.items.length == 2,
            )
            as CommentsLoaded;
    expect(retried.replies[5]!.failure, isNull);
    expect(retried.replies[5]!.hasMore, isFalse);
  });

  test('a reply to an unopened thread shows at once, then older replies join '
      'without a duplicate', () async {
    replyComments(items: [commentJson(5, 'Nice', replies: 1)]);
    final gate = Completer<void>();
    kit.adapter.on('GET', '/home/stories/11/comments/5/replies', (_) async {
      await gate.future;
      return FakeResponse.json(200, {
        'data': {
          'data': [
            commentJson(6, 'Thanks', parent: 5),
            commentJson(8, 'Same!', parent: 5, mine: true),
          ],
          'current_page': 1,
          'last_page': 1,
        },
      });
    });
    kit.adapter.reply('POST', '/home/stories/11/comments/5/replies', 201, {
      'data': commentJson(8, 'Same!', parent: 5, mine: true),
    });
    await open();
    final posted =
        await after(
              const CommentPostRequested('Same!', parentId: 5),
              (s) => s is CommentPosted,
            )
            as CommentPosted;
    expect(posted.replies[5]!.items.map((c) => c.id), [8]);
    expect(posted.replies[5]!.hasMore, isTrue);
    expect(posted.items.single.replyCount, 2);
    final done = bloc.stream.firstWhere(
      (s) => s is CommentsLoaded && s.replies[5]!.items.length == 2,
    );
    gate.complete();
    final loaded = await done as CommentsLoaded;
    expect(loaded.replies[5]!.items.map((c) => c.id), [6, 8]);
    expect(loaded.replies[5]!.hasMore, isFalse);
    expect(loaded.replies[5]!.loadingMore, isFalse);
  });
}
