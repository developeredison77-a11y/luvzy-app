import 'dart:io';

import 'package:flutter/widgets.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/data/call_models.dart';
import 'package:luvzy_app/features/calls/data/call_permissions.dart';
import 'package:luvzy_app/features/calls/data/rtc_engine_gateway.dart';
import 'package:luvzy_app/features/calls/presentation/state/call_controller.dart';
import 'package:luvzy_app/features/stories/data/story_models.dart';
import 'package:luvzy_app/features/stories/data/story_repository.dart';
import 'package:luvzy_app/features/stories/presentation/screens/home_screen.dart';
import 'package:luvzy_app/features/stories/presentation/state/story_providers.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _story(
  int id,
  int authorId,
  String author, {
  bool mine = false,
  bool viewed = false,
  bool following = false,
  String status = 'approved',
  String? reaction,
  String media = 'image',
  String? caption,
}) => {
  'id': id,
  'user_id': authorId,
  'author': {
    'id': authorId,
    'name': author,
    'age': 25,
    'city': 'Pune',
    'online': true,
    'photo': null,
  },
  'caption': caption ?? 'Caption $id',
  'media_type': media,
  'media_url': 'http://localhost/api/v1/home/stories/$id/media',
  'status': status,
  'created_at': '2026-11-19T08:00:00+00:00',
  'published_at': '2026-11-19T08:00:00+00:00',
  'expires_at': '2026-11-20T08:00:00+00:00',
  'is_mine': mine,
  'is_following': following,
  'viewed': viewed,
  'view_count': 3,
  'reaction': reaction,
  'reaction_count': 1,
  'comment_count': 2,
};

Map<String, Object?> _comment(
  int id,
  String body, {
  int? parent,
  bool mine = false,
  int replies = 0,
}) => {
  'id': id,
  'parent_id': parent,
  'body': body,
  'created_at': '2026-11-19T09:00:00+00:00',
  'can_delete': mine,
  'reply_count': replies,
  'author': {'id': mine ? 1 : 9, 'name': mine ? 'Test' : 'Ana'},
};

FakeTransport _homeTransport({
  List<Map<String, Object?>>? feed,
  List<Map<String, Object?>> mine = const [],
}) => FakeTransport()
  ..reply('GET', '/auth/me', 200, {
    'user': {
      'id': 1,
      'name': 'Test User',
      'profile_type': 'boy',
      'date_of_birth': '1998-04-02',
      'city': 'Mumbai',
      'photo': null,
    },
  })
  ..reply('GET', '/home', 200, {
    'profile': {
      'id': 1,
      'name': 'Test User',
      'bio': 'Hello there',
      'work': 'Engineer',
      'interests': ['Music'],
      'online': true,
    },
  })
  ..reply('GET', '/wallet', 200, {
    'data': {
      'balance': 275,
      'payments': {'enabled': true},
    },
  })
  ..reply('GET', '/home/active-profiles', 200, {
    'data': [
      {
        'profile_key': 'key1',
        'name': 'Ana',
        'age': 24,
        'photo': null,
        'liked': false,
        'interested': false,
        'video_call_enabled': true,
        'audio_call_enabled': true,
        'chat_enabled': true,
        'coins_per_minute_video': 9,
        'coins_per_minute_audio': 15,
      },
    ],
    'online_count': 7,
  })
  ..reply('GET', '/home/stories/settings', 200, {
    'enabled': true,
    'comments_enabled': true,
    'reactions_enabled': true,
  })
  ..reply('GET', '/home/stories', 200, {
    'data': feed ?? [_story(11, 9, 'Ana', caption: 'Golden hour')],
    'next_cursor': null,
  })
  ..reply('GET', '/home/stories/mine', 200, {'data': mine});

void main() {
  group('StoryRepository', () {
    test(
      'upload sends multipart media and caption with a long timeout',
      () async {
        final transport = FakeTransport()
          ..reply('POST', '/home/stories', 201, {
            'data': _story(40, 1, 'Test User', mine: true, status: 'pending'),
            'moderation_status': 'pending',
            'video_duration_seconds': null,
          });
        final repository = StoryRepository(testApi(transport));
        final result = await repository.upload(
          ApiUpload.bytes(
            field: 'media',
            filename: 'moment.jpg',
            contentType: 'image/jpeg',
            bytes: [1, 2, 3, 4],
          ),
          caption: '  Sunset  ',
        );
        final request = transport.requests.single;
        expect(request.method, 'POST');
        expect(request.uri.path, '/api/mobile/v1/home/stories');
        expect(request.body, isNull);
        expect(request.fields, {'caption': 'Sunset'});
        final upload = request.uploads!.single;
        expect(upload.field, 'media');
        expect(upload.filename, 'moment.jpg');
        expect(upload.contentType, 'image/jpeg');
        expect(upload.length, 4);
        expect(await upload.open().expand((b) => b).toList(), [1, 2, 3, 4]);
        expect(request.timeout, greaterThan(const Duration(minutes: 1)));
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(result.pendingReview, isTrue);
        expect(result.story.status, StoryStatus.pending);
      },
    );

    test('an empty caption sends no caption field', () async {
      final transport = FakeTransport()
        ..reply('POST', '/home/stories', 201, {
          'data': _story(41, 1, 'Test User', mine: true),
          'moderation_status': 'approved',
        });
      final result = await StoryRepository(testApi(transport)).upload(
        ApiUpload.bytes(
          field: 'media',
          filename: 'clip.mp4',
          contentType: 'video/mp4',
          bytes: [9],
        ),
      );
      expect(transport.requests.single.fields, isEmpty);
      expect(result.pendingReview, isFalse);
    });

    test('ApiUpload.file streams from disk and detects the type', () async {
      final dir = Directory.systemTemp.createTempSync('luvzy_upload');
      addTearDown(() => dir.deleteSync(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}pic.PNG')
        ..writeAsBytesSync([5, 6, 7]);
      final upload = await ApiUpload.file(field: 'media', path: file.path);
      expect(upload.filename, 'pic.PNG');
      expect(upload.contentType, 'image/png');
      expect(upload.length, 3);
      expect(await upload.open().expand((b) => b).toList(), [5, 6, 7]);
    });

    test(
      'feed passes the cursor, reactions and comments use the right verbs',
      () async {
        final transport = FakeTransport()
          ..reply('GET', '/home/stories', 200, {
            'data': [_story(1, 9, 'A')],
            'next_cursor': 'abc',
          })
          ..reply('PUT', '/home/stories/1/reaction', 200, {
            'active': true,
            'reaction': '🔥',
            'reaction_count': 4,
          })
          ..reply('GET', '/home/stories/1/comments', 200, {
            'data': {
              'data': [_comment(5, 'Nice', replies: 1)],
              'current_page': 1,
              'last_page': 2,
            },
          })
          ..reply('DELETE', '/home/stories/1', 200, {
            'message': 'Story deleted.',
          })
          ..reply('POST', '/home/stories/1/reports', 201, {
            'message': 'Story reported for review.',
            'duplicate': false,
          });
        final repository = StoryRepository(testApi(transport));
        final page = await repository.feed(cursor: 'prev');
        expect(page.nextCursor, 'abc');
        expect(transport.requests.first.uri.queryParameters, {
          'filter': 'all',
          'cursor': 'prev',
        });
        expect(await repository.react(1, '🔥'), 4);
        expect(
          transport.bodyOf(
            transport.sent('PUT', '/home/stories/1/reaction').single,
          ),
          {'reaction': '🔥', 'active': true},
        );
        await repository.react(1, null);
        expect(
          transport.bodyOf(
            transport.sent('PUT', '/home/stories/1/reaction').last,
          ),
          {'reaction': null, 'active': false},
        );
        final comments = await repository.comments(1);
        expect(comments.hasMore, isTrue);
        expect(comments.items.single.replyCount, 1);
        await repository.delete(1);
        expect(transport.sent('DELETE', '/home/stories/1'), hasLength(1));
        expect(
          await repository.report(1, 'spam'),
          'Story reported for review.',
        );
        expect(
          transport.bodyOf(
            transport.sent('POST', '/home/stories/1/reports').single,
          ),
          {'category': 'spam'},
        );
      },
    );

    test('reaction set matches the backend allow-list', () {
      expect(storyReactions, ['❤️', '😂', '😮', '😍', '😢', '🔥']);
    });
  });

  group('StoriesNotifier', () {
    test(
      'groups other authors, puts followed first and keeps own separate',
      () async {
        final transport = _homeTransport(
          feed: [
            _story(1, 9, 'Ana'),
            _story(2, 8, 'Mira', following: true, viewed: true),
            _story(3, 9, 'Ana'),
            _story(4, 1, 'Test User', mine: true),
          ],
          mine: [_story(4, 1, 'Test User', mine: true)],
        );
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final sub = container.listen(storiesProvider, (_, __) {});
        addTearDown(sub.close);
        final data = await container.read(storiesProvider.future);
        final groups = data.groups;
        expect(groups.map((g) => g.author.name), ['Mira', 'Ana']);
        expect(groups[1].stories.map((s) => s.id), [1, 3]);
        expect(groups[0].viewed, isTrue);
        expect(groups[1].viewed, isFalse);
        expect(data.ownLive.single.id, 4);
      },
    );

    test(
      'a refused feed still shows the own stories with a profile hint',
      () async {
        final transport = _homeTransport(
          mine: [_story(4, 1, 'Test', mine: true)],
        )..reply('GET', '/home/stories', 403, {'message': 'x'});
        final container = testContainer(transport);
        addTearDown(container.dispose);
        final sub = container.listen(storiesProvider, (_, __) {});
        addTearDown(sub.close);
        final data = await container.read(storiesProvider.future);
        expect(data.feed, isEmpty);
        expect(data.feedError, contains('Complete your profile'));
        expect(data.mine, hasLength(1));
      },
    );

    test('react updates the story and reverts on failure', () async {
      final transport = _homeTransport()
        ..reply('PUT', '/home/stories/11/reaction', 200, {
          'active': true,
          'reaction': '😍',
          'reaction_count': 9,
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final sub = container.listen(storiesProvider, (_, __) {});
      addTearDown(sub.close);
      final notifier = container.read(storiesProvider.notifier);
      final story = (await container.read(storiesProvider.future)).feed.single;
      expect(await notifier.react(story, '😍'), isNull);
      var current = container.read(storiesProvider).value!.feed.single;
      expect(current.reaction, '😍');
      expect(current.reactionCount, 9);

      transport.reply('PUT', '/home/stories/11/reaction', 403, {
        'message': 'Story reactions are disabled.',
      });
      expect(
        await notifier.react(current, '🔥'),
        'Story reactions are disabled.',
      );
      current = container.read(storiesProvider).value!.feed.single;
      expect(current.reaction, '😍');
    });
  });

  group('StoryCommentsController', () {
    test('loads, posts with a retry-safe key, replies and deletes', () async {
      final transport = _homeTransport()
        ..reply('GET', '/home/stories/11/comments', 200, {
          'data': {
            'data': [_comment(5, 'Nice', replies: 1)],
            'current_page': 1,
            'last_page': 1,
          },
        })
        ..reply('GET', '/home/stories/11/comments/5/replies', 200, {
          'data': {
            'data': [_comment(6, 'Thanks', parent: 5)],
            'current_page': 1,
            'last_page': 1,
          },
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final sub = container.listen(storyCommentsProvider(11), (_, __) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      final controller = container.read(storyCommentsProvider(11).notifier);
      expect(
        container.read(storyCommentsProvider(11)).items.single.body,
        'Nice',
      );
      await controller.loadReplies(5);
      expect(
        container.read(storyCommentsProvider(11)).replies[5]!.single.body,
        'Thanks',
      );

      var attempts = 0;
      transport.on('POST', '/home/stories/11/comments', (request) {
        attempts++;
        if (attempts == 1) throw const SocketException('offline');
        return jsonResponse(201, {'data': _comment(7, 'Lovely', mine: true)});
      });
      expect(await controller.post('Lovely'), contains('Could not reach'));
      expect(await controller.post('Lovely'), isNull);
      final keys = transport
          .sent('POST', '/home/stories/11/comments')
          .map((r) => transport.bodyOf(r)['idempotency_key'])
          .toList();
      expect(keys[0], keys[1]);
      expect(container.read(storyCommentsProvider(11)).items.first.id, 7);

      transport.reply('POST', '/home/stories/11/comments/5/replies', 201, {
        'data': _comment(8, 'Same!', parent: 5, mine: true),
      });
      expect(await controller.post('Same!', parentId: 5), isNull);
      final state = container.read(storyCommentsProvider(11));
      expect(state.replies[5]!.map((c) => c.id), [6, 8]);
      expect(state.items.firstWhere((c) => c.id == 5).replyCount, 2);

      transport.reply('DELETE', '/home/stories/11/comments/7', 200, {
        'message': 'Comment deleted.',
      });
      expect(await controller.delete(state.items.first), isNull);
      expect(
        container.read(storyCommentsProvider(11)).items.any((c) => c.id == 7),
        isFalse,
      );
    });

    test('shows the body validation message from the server', () async {
      final transport = _homeTransport()
        ..reply('GET', '/home/stories/11/comments', 200, {
          'data': {'data': [], 'current_page': 1, 'last_page': 1},
        })
        ..reply('POST', '/home/stories/11/comments', 422, {
          'message': 'The body field is required.',
          'errors': {
            'body': ['Comment text is required.'],
          },
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final sub = container.listen(storyCommentsProvider(11), (_, __) {});
      addTearDown(sub.close);
      await Future<void>.delayed(Duration.zero);
      final controller = container.read(storyCommentsProvider(11).notifier);
      expect(await controller.post('<b></b>'), 'Comment text is required.');
    });
  });

  group('HomeScreen', () {
    testWidgets(
      'renders active members, stories, profile and honest empty states',
      (tester) async {
        ignoreTestFontOverflow();
        final transport = _homeTransport(
          mine: [_story(4, 1, 'Test User', mine: true)],
        );
        await pumpScreen(tester, const HomeScreen(), transport);
        expect(find.text('7 online'), findsOneWidget);
        expect(find.text('Ana, 24'), findsOneWidget);
        expect(find.text('9 coins/min'), findsOneWidget);
        expect(find.text('Connect'), findsOneWidget);
        expect(find.text('Your story'), findsOneWidget);
        expect(find.text('Ana'), findsWidgets);
        expect(find.text('Test User, 28'), findsOneWidget);
        expect(find.text('Mumbai · boy profile'), findsOneWidget);
        expect(find.text('275 coins · Buy more'), findsOneWidget);
        expect(find.text('Photo posts are not available yet.'), findsOneWidget);
        expect(find.text('Daily goals are not available yet.'), findsOneWidget);
        // No invented numbers or sample wording remains.
        expect(find.textContaining('sample'), findsNothing);
        expect(find.textContaining('demo'), findsNothing);
        expect(find.textContaining('38 of 60'), findsNothing);
      },
    );

    testWidgets('shows error states for members and stories', (tester) async {
      ignoreTestFontOverflow();
      final transport = _homeTransport()
        ..reply('GET', '/home/active-profiles', 500, {'message': 'Boom.'})
        ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
        ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
      await pumpScreen(tester, const HomeScreen(), transport);
      expect(find.text('Members unavailable'), findsOneWidget);
      expect(find.text('Stories unavailable'), findsOneWidget);
      expect(find.text('Retry'), findsNWidgets(2));
    });

    testWidgets('Connect on an active member places a call by profile key', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = _homeTransport()
        ..reply('POST', '/calls', 201, {
          'data': {
            'call': {
              'id': 5,
              'type': 'video',
              'status': 'ringing',
              'direction': 'outgoing',
              'peer': {'id': 9, 'name': 'Ana', 'age': 24},
              'rate_coins_per_minute': 9,
              'is_billable': true,
              'ring_expires_at': '2999-01-01T00:00:00+00:00',
            },
            'rtc': {
              'app_id': 'agora-app',
              'channel': 'lvz_5',
              'uid': 12,
              'token': 'tok',
              'expires_at': '2999-01-01T00:00:00+00:00',
            },
          },
        });
      final container = await pumpScreen(
        tester,
        const HomeScreen(),
        transport,
        overrides: [
          callConfigProvider.overrideWith(
            (ref) async => const CallConfig(enabled: true, appId: 'agora-app'),
          ),
          rtcEngineFactoryProvider.overrideWithValue(() => FakeRtc()),
          callPermissionsProvider.overrideWithValue(FakePermissions()),
        ],
        otherRoutes: {'/call/live': const Text('live call screen')},
      );
      await tester.tap(find.text('Connect'));
      await tester.pumpAndSettle();
      expect(find.text('Call Ana?'), findsOneWidget);
      await tester.tap(find.text('Start call'));
      await tester.pumpAndSettle();
      final body = transport.bodyOf(transport.sent('POST', '/calls').single);
      expect(body['profile_key'], 'key1');
      expect(body['type'], 'video');
      expect(body.containsKey('callee_id'), isFalse);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('girls send interest to an active boy', (tester) async {
      ignoreTestFontOverflow();
      final transport = _homeTransport()
        ..reply('PUT', '/home/active-profiles/key1/interest', 200, {
          'active': true,
        });
      await pumpScreen(
        tester,
        const HomeScreen(),
        transport,
        profileType: 'girl',
      );
      expect(find.text('Send interest'), findsOneWidget);
      await tester.tap(find.text('Send interest'));
      await tester.pumpAndSettle();
      expect(
        transport.bodyOf(
          transport.sent('PUT', '/home/active-profiles/key1/interest').single,
        ),
        {'active': true},
      );
      expect(find.text('Undo interest'), findsOneWidget);
    });

    testWidgets('opens a story, reacts and closes', (tester) async {
      ignoreTestFontOverflow();
      final transport = _homeTransport()
        ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
        ..reply('PUT', '/home/stories/11/reaction', 200, {
          'active': true,
          'reaction': '🔥',
          'reaction_count': 2,
        });
      await pumpScreen(tester, const HomeScreen(), transport);
      await tester.tap(find.text('Ana').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Golden hour'), findsOneWidget);
      expect(find.byTooltip('Report story'), findsOneWidget);
      expect(find.byTooltip('Comments'), findsOneWidget);
      expect(transport.sent('POST', '/home/stories/11/view'), hasLength(1));
      await tester.tap(find.byTooltip('React 🔥'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        transport.bodyOf(
          transport.sent('PUT', '/home/stories/11/reaction').single,
        ),
        {'reaction': '🔥', 'active': true},
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('🔥✓'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Golden hour'), findsNothing);
    });
  });
}
