// Port of the StoryCommentsController scenarios of test/stories_test.dart
// (load, replies, retry-safe post, reply, delete, body validation message).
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
    expect(withReplies.replies[5]!.single.body, 'Thanks');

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
              (s) => s is CommentPosted && s.replies[5]?.length == 2,
            )
            as CommentPosted;
    expect(reply.replies[5]!.map((c) => c.id), [6, 8]);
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
                  s is CommentsLoaded && s.currentPage == 2 && !s.loadingMore,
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
}
