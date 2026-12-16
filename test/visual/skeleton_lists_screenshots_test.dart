// Screenshot harness for the list/thread loading skeletons of chat, calls,
// notifications, ratings, safety and stories (comments, my stories). Same
// idea and output as skeleton_screenshots_test.dart: for every screen it
// writes `<screen>-loading.png` and `<screen>-loaded.png` (360x800 dp at
// device pixel ratio 2 unless the entry asks for a taller view); the loading
// bones must sit exactly where the loaded content is.
//
// Skipped unless `--dart-define=LUVZY_SHOTS_DIR=<dir>` is given. Exceptions
// raised while rendering go to `exceptions.txt` next to the images.
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_state.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/widgets/call_summary_view.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/pages/calls_page.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart'
    show CallPeer, CallRating, CallRecord, CallStatus, CallType;
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/bloc/chats_event.dart';
import 'package:luvzy_app/modules/chat/chats/presentation/pages/chats_page.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/bloc/thread_event.dart';
import 'package:luvzy_app/modules/chat/thread/presentation/pages/thread_page.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_event.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/pages/inbox_page.dart';
import 'package:luvzy_app/modules/ratings/data/datasources/ratings_remote_data_source.dart';
import 'package:luvzy_app/modules/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:luvzy_app/modules/ratings/domain/usecases/get_host_ratings.dart';
import 'package:luvzy_app/modules/ratings/domain/usecases/watch_ratings_changes.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/bloc/ratings_bloc.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/bloc/ratings_event.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/pages/ratings_page.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_event.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/pages/blocked_page.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_event.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/pages/story_comments_page.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_event.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/pages/my_stories_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../fakes/calls/call_alerts_fakes.dart';
import '../fakes/calls/call_harness.dart';
import '../fakes/chat/chat_kit.dart';
import '../fakes/core/fake_http_adapter.dart';
import '../fakes/notifications/notifications_kit.dart';
import '../fakes/safety/safety_kit.dart';
import '../fakes/stories/stories_kit.dart';
import '../fakes/support/module_test_kit.dart';
import '../helpers/app_fonts.dart';
import '../helpers/fake_photos.dart';

const _shotsDir = String.fromEnvironment('LUVZY_SHOTS_DIR');
const _width = 360.0;
const _defaultHeight = 800.0;
const _dpr = 2.0;

/// What a screen needs to be shot: the fake API of one state and the page.
class _Env {
  _Env({required this.loading});

  final kit = ModuleTestKit();

  /// True for the loading shot: [gate]d requests are held.
  final bool loading;
  final gates = <Completer<FakeResponse>>[];
  final disposers = <Future<void> Function()>[];

  FakeHttpAdapter? _adapter;
  CallHarness? _calls;

  FakeHttpAdapter get adapter => _adapter ?? kit.adapter;

  /// The call harness (its own fake API); `gate` then talks to it.
  CallHarness get calls {
    final existing = _calls;
    if (existing != null) return existing;
    final harness = CallHarness();
    _calls = harness;
    _adapter = harness.api;
    disposers.add(harness.dispose);
    return harness;
  }

  /// Answers `GET [path]` with [response] in the loaded shot and holds it
  /// (until the test ends) in the loading shot.
  void gate(String path, FakeResponse Function(RecordedRequest) response) {
    final held = Completer<FakeResponse>();
    gates.add(held);
    adapter.on('GET', path, (request) {
      if (loading) return held.future;
      return response(request);
    });
  }

  ChatKit chat() {
    final chat = ChatKit(kit);
    disposers.add(chat.dispose);
    return chat;
  }
}

class _Screen {
  const _Screen({
    required this.name,
    required this.page,
    this.serve,
    this.height = _defaultHeight,
    this.ownScaffold = true,
  });

  /// File name stem, `<name>-loading.png` and `<name>-loaded.png`.
  final String name;
  final void Function(_Env env)? serve;
  final Widget Function(_Env env) page;

  /// Logical height of the view; taller shows more list rows.
  final double height;

  /// The page has its own Scaffold (an app bar); the others get one.
  final bool ownScaffold;
}

String _photo(int id) => FakePhotos.url(id);

Map<String, Object?> _conversation(
  int id,
  String name,
  String body, {
  bool mine = false,
  int unread = 0,
}) {
  final json = chatConversationJson(
    id: id,
    name: name,
    unread: unread,
    latest: chatMessageJson(id, body, mine: mine),
  );
  (json['participant']! as Map<String, Object?>)['photo'] = _photo(id);
  return json;
}

const _people = ['Ananya Sharma', 'Meera', 'Kavya Iyer', 'Diya', 'Ishita Rao'];

List<Map<String, Object?>> _call(int id, {bool incoming = false}) => [
  callJson(
      id: id,
      status: id % 3 == 0 ? 'missed' : 'ended',
      duration: id % 3 == 0 ? 0 : 135,
      direction: incoming ? 'incoming' : 'outgoing',
      type: id.isEven ? 'video' : 'audio',
      billable: false,
      answered: id % 3 != 0,
    )
    ..['peer'] = {
      'id': 100 + id,
      'name': _people[id % _people.length],
      'age': 24,
      'photo': _photo(id),
      'role': 'girl',
      'call_options': {'audio': true, 'video': true},
    },
];

CallRecord _summaryCall() => CallRecord(
  id: 5,
  type: CallType.video,
  status: CallStatus.ended,
  direction: 'outgoing',
  peer: const CallPeer(id: 9, name: 'Ananya Sharma', age: 24),
  rateCoinsPerMinute: 40,
  isBillable: true,
  billedMinutes: 3,
  coinsCharged: 120,
  durationSeconds: 135,
  answeredAt: DateTime(2026, 12, 1, 18),
  rating: const CallRating(canRate: true),
);

final _screens = <_Screen>[
  _Screen(
    name: 'chats',
    height: 900,
    serve: (env) => env.gate(
      '/chat/conversations',
      (_) => FakeResponse.json(
        200,
        chatConversationsJson([
          _conversation(1, _people[0], 'Hey, how was your day?', unread: 3),
          _conversation(2, _people[1], 'See you in the evening', mine: true),
          _conversation(3, _people[2], 'Sent you a photo'),
          _conversation(4, _people[3], 'Good morning!', mine: true),
          _conversation(5, _people[4], 'Let us talk later', unread: 1),
          _conversation(6, _people[0], 'Okay, bye for now', mine: true),
        ]),
      ),
    ),
    page: (env) => BlocProvider(
      create: (_) => env.chat().chatsBloc()..add(const ChatsStarted()),
      child: const ChatsPage(),
    ),
    ownScaffold: false,
  ),
  _Screen(
    name: 'thread',
    serve: (env) {
      env.gate(
        '/chat/conversations/5',
        (_) => FakeResponse.json(200, {
          'data': _conversation(
            5,
            'Ananya Sharma',
            'Perfect, talk to you then',
          ),
        }),
      );
      env.gate(
        '/chat/conversations/5/messages',
        (_) => FakeResponse.json(
          200,
          chatMessagesJson([
            chatMessageJson(1, 'Hi! I saw your profile and liked it'),
            chatMessageJson(
              2,
              'Hello, thank you. How is your day going?',
              mine: true,
            ),
            chatMessageJson(3, 'Good, just back from work. What about you?'),
            chatMessageJson(4, 'Same here, relaxing at home', mine: true),
            chatMessageJson(5, 'Nice! Do you want to talk in the evening?'),
            chatMessageJson(6, 'Yes, around eight works for me', mine: true),
            chatMessageJson(7, 'Perfect, talk to you then'),
            chatMessageJson(8, 'See you', mine: true),
            chatMessageJson(9, 'Bye for now'),
          ]),
        ),
      );
      env.adapter.reply('PATCH', '/chat/conversations/5/read', 200, {
        'read_count': 1,
      });
    },
    page: (env) {
      final chat = env.chat();
      return BlocProvider(
        create: (_) =>
            chat.threadBloc()..add(const ThreadStarted(conversationId: 5)),
        child: const ThreadPage(),
      );
    },
  ),
  _Screen(
    name: 'calls',
    height: 1000,
    serve: (env) {
      env.calls;
      env.gate(
        '/calls',
        (_) => FakeResponse.json(200, {
          'data': [for (var i = 1; i <= 6; i++) ..._call(i)],
          'meta': {'current_page': 1, 'last_page': 1},
        }),
      );
    },
    page: (env) {
      final h = env.calls;
      return MultiBlocProvider(
        providers: [
          BlocProvider<CallsBloc>(
            create: (_) =>
                callsBlocFor(h.repository)..add(const CallsStarted()),
          ),
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<CallAlertsBloc>.value(
            value: CallAlertsRig(h.repository).bloc,
          ),
        ],
        child: const CallsPage(),
      );
    },
    ownScaffold: false,
  ),
  _Screen(
    name: 'calls-first-load',
    height: 1000,
    serve: (env) {
      env.calls;
      env.adapter.reply('GET', '/calls', 200, {
        'data': [for (var i = 1; i <= 6; i++) ..._call(i)],
        'meta': {'current_page': 1, 'last_page': 1},
      });
    },
    page: (env) {
      final h = env.calls;
      return MultiBlocProvider(
        providers: [
          BlocProvider<CallsBloc>(
            // Before the first event the bloc is in its initial state: the
            // loading shot never starts it.
            create: (_) {
              final bloc = callsBlocFor(h.repository);
              if (!env.loading) bloc.add(const CallsStarted());
              return bloc;
            },
          ),
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<CallAlertsBloc>.value(
            value: CallAlertsRig(h.repository).bloc,
          ),
        ],
        child: const CallsPage(),
      );
    },
    ownScaffold: false,
  ),
  _Screen(
    name: 'call-summary',
    page: (env) {
      final h = env.calls;
      final state = env.loading
          ? CallSummaryRefreshing(call: _summaryCall(), reason: null)
          : CallSummaryReady(call: _summaryCall(), reason: null);
      return BlocProvider<CallSummaryBloc>(
        create: (_) => callSummaryBlocFor(h.repository),
        child: CallSummaryView(state: state, onDone: () {}),
      );
    },
  ),
  _Screen(
    name: 'inbox',
    height: 1000,
    serve: (env) => env.gate(
      '/notifications',
      (_) => FakeResponse.json(200, {
        'data': [
          for (var i = 0; i < 7; i++)
            {
              'id': i + 1,
              'title': i % 3 == 2
                  ? 'Welcome'
                  : 'New message from ${_people[i % 4]}',
              'message': i % 3 == 2
                  ? 'Complete your profile to get more likes.'
                  : 'Hey, how was your day? Let us talk in the evening.',
              'category': i % 3 == 2 ? 'system' : 'chats',
              'person': i % 3 == 2
                  ? null
                  : {'id': i, 'name': _people[i % 4], 'photo': _photo(i + 1)},
              'read_at': i < 2 ? null : '2026-12-01T09:00:00+00:00',
              'created_at': '2026-12-01T0${9 + i % 9}:00:00+00:00',
            },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'unread_count': 2},
      }),
    ),
    page: (env) {
      final notifications = NotificationsKit(env.kit);
      return BlocProvider(
        create: (_) => notifications.inboxBloc()..add(const InboxStarted()),
        child: const InboxPage(),
      );
    },
  ),
  _Screen(
    name: 'ratings',
    height: 900,
    serve: (env) => env.gate(
      '/host/ratings',
      (_) => FakeResponse.json(200, {
        'summary': {
          'average': 4.6,
          'total': 128,
          'distribution': {'1': 2, '2': 3, '3': 8, '4': 25, '5': 90},
        },
        'data': [
          for (var i = 1; i <= 4; i++)
            {
              'call_id': i,
              'stars': 5 - i % 3,
              'comment': i == 2 ? null : 'Lovely conversation, very kind.',
              'created_at': '2026-12-10T10:00:00+05:30',
              'call_type': i.isEven ? 'video' : 'audio',
              'duration_seconds': 135,
              'rater': {'name': 'Rahul Verma', 'photo': _photo(i)},
            },
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'per_page': 20, 'total': 4},
      }),
    ),
    page: (env) {
      final repository = RatingsRepositoryImpl(
        RatingsRemoteDataSource(env.kit.api),
        env.kit.hub,
      );
      return BlocProvider(
        create: (_) => RatingsBloc(
          getRatings: GetHostRatings(repository),
          watchChanges: WatchRatingsChanges(repository),
        )..add(const RatingsStarted()),
        child: const RatingsPage(),
      );
    },
  ),
  _Screen(
    name: 'blocked',
    height: 1000,
    serve: (env) => env.gate(
      '/safety/blocked',
      (_) => FakeResponse.json(
        200,
        blockedPageJson([
          for (var i = 1; i <= 7; i++)
            blockedJson(
              i,
              'Rohan Mehta',
              age: 24 + i,
              scope: i % 3 == 0 ? 'chat' : null,
            )..['photo'] = _photo(i),
        ]),
      ),
    ),
    page: (env) {
      final safety = SafetyKit(env.kit);
      return BlocProvider(
        create: (_) => safety.blockedBloc()..add(const BlockedStarted()),
        child: const BlockedPage(),
      );
    },
  ),
  _Screen(
    name: 'story-comments',
    serve: (env) => env.gate(
      '/home/stories/11/comments',
      (_) => FakeResponse.json(200, {
        'data': {
          'data': [
            for (var i = 0; i < 8; i++)
              commentJson(
                100 - i,
                const [
                  'Beautiful picture, loved it!',
                  'Where was this taken?',
                  'So pretty, you look amazing',
                  'Great vibes',
                ][i % 4],
              )..['author'] = {'id': 9, 'name': _people[i % 4]},
          ],
          'current_page': 1,
          'last_page': 1,
        },
      }),
    ),
    page: (env) {
      final stories = StoriesKit(env.kit);
      env.disposers.add(stories.dispose);
      return BlocProvider(
        create: (_) => stories.commentsBloc()..add(const CommentsStarted(11)),
        child: const StoryCommentsPage(),
      );
    },
  ),
  _Screen(
    name: 'my-stories',
    serve: (env) => env.gate(
      '/home/stories/mine',
      (_) => FakeResponse.json(200, {
        'data': [
          for (var i = 0; i < 8; i++)
            storyJson(
              i + 1,
              1,
              'You',
              mine: true,
              caption: const [
                'Sunset at the beach',
                'Coffee time with friends',
                'Weekend trip to the hills',
              ][i % 3],
            ),
        ],
      }),
    ),
    page: (env) {
      final stories = StoriesKit(env.kit);
      env.disposers.add(stories.dispose);
      return BlocProvider(
        create: (_) => stories.mineBloc()..add(const MineStarted()),
        child: const MyStoriesPage(),
      );
    },
  ),
];

/// Writes each captured image into [dir] under the name the test asks for.
class _ShotWriter extends GoldenFileComparator {
  _ShotWriter(this.dir);

  final String dir;

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    await update(golden, imageBytes);
    return true;
  }

  @override
  Future<void> update(Uri golden, Uint8List imageBytes) async {
    final file = File('$dir/${golden.pathSegments.last}');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(imageBytes);
  }
}

final _exceptions = <String>[];

Future<void> _shoot(
  WidgetTester tester,
  _Screen screen, {
  required bool loading,
}) async {
  tester.view.physicalSize = Size(_width * _dpr, screen.height * _dpr);
  tester.view.devicePixelRatio = _dpr;
  addTearDown(tester.view.reset);

  final env = _Env(loading: loading);
  screen.serve?.call(env);
  final page = screen.page(env);
  addTearDown(() async {
    for (final gate in env.gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    for (final dispose in env.disposers) {
      await dispose();
    }
    await env.kit.dispose();
  });

  await pumpRouted(
    tester,
    mediaAuth: MediaAuth(env.kit.api),
    initial: '/shot',
    routes: [
      GoRoute(
        path: '/shot',
        builder: (context, state) =>
            screen.ownScaffold ? page : Scaffold(body: page),
      ),
    ],
  );
  await tester.pumpAndSettle();
  if (!loading) await FakePhotos.settle(tester);
  final name = '${screen.name}-${loading ? 'loading' : 'loaded'}';
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$name.png'));
  final error = tester.takeException();
  if (error != null) _exceptions.add('$name: $error');

  // Release the held requests so no request timeout outlives the test.
  for (final gate in env.gates) {
    if (!gate.isCompleted) {
      gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
  }
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  tester.takeException();
}

void main() {
  if (_shotsDir.isEmpty) {
    test(
      'skeleton screenshots',
      () {},
      skip: 'set --dart-define=LUVZY_SHOTS_DIR=<dir> to capture',
    );
    return;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FakePhotos.install();
    await loadAppFonts();
    WidgetsApp.debugAllowBannerOverride = false;
    goldenFileComparator = _ShotWriter(_shotsDir);
  });

  tearDownAll(() async {
    final file = File('$_shotsDir/exceptions.txt');
    await file.parent.create(recursive: true);
    await file.writeAsString(
      _exceptions.isEmpty ? 'none\n' : '${_exceptions.join('\n---\n')}\n',
    );
  });

  for (final screen in _screens) {
    for (final loading in const [true, false]) {
      testWidgets('${screen.name} ${loading ? 'loading' : 'loaded'}', (
        tester,
      ) async {
        // Real (blurred) shadows so glows look as on a device.
        debugDisableShadows = false;
        try {
          await _shoot(tester, screen, loading: loading);
        } finally {
          debugDisableShadows = true;
        }
      });
    }
  }
}
