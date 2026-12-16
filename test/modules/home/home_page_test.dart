// Home page tests: strict website parity (order and exact texts of every
// section), the random call banner as one tap target, the active strip
// without overflow at large text scales, per-section loading and errors,
// pull to refresh, likes, interest and the Spotlight cards.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/shared/widgets/error_note.dart';
import 'package:luvzy_app/shared/widgets/network_unavailable_view.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/active_profile.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/active_member_tile.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_active_card.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_active_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_active_section.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/profile_title.dart';

class _Page {
  _Page(this.kit, this.home, this.router, this.calls);

  final ModuleTestKit kit;
  final HomeKit home;
  final GoRouter router;

  /// The app-scoped call bloc `startCall` talks to.
  final CallHarness calls;
}

/// Pumps the Home page. With [size] the screen is that many logical pixels
/// (a phone); otherwise a tall one. [textScale] is the system font scale.
Future<_Page> _pump(
  WidgetTester tester, {
  String role = 'boy',
  void Function(HomeKit home)? setup,
  Size? size,
  double textScale = 1,
}) async {
  if (size == null) {
    useTallScreen(tester);
  } else {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final kit = ModuleTestKit();
  final home = HomeKit(kit, role: role);
  setup?.call(home);
  final calls = CallHarness();
  final homeBloc = home.homeBloc()..add(const HomeStarted());
  final railBloc = home.railBloc()..add(const StoriesRailStarted());
  addTearDown(() async {
    AppToast.dismiss();
    unawaited(homeBloc.close());
    unawaited(railBloc.close());
    await calls.close(tester);
    await home.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: AppRoutes.home,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => MultiBlocProvider(
          providers: [
            BlocProvider<HomeBloc>.value(value: homeBloc),
            BlocProvider<StoriesRailBloc>.value(value: railBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: const Scaffold(body: HomePage()),
        ),
      ),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.online, 'page-online'),
      stubRoute(AppRoutes.likes, 'page-likes'),
      stubRoute(AppRoutes.chats, 'page-chats'),
      stubRoute(AppRoutes.thread, 'page-thread'),
      stubRoute(AppRoutes.spotlight, 'page-spotlight'),
    ],
  );
  return _Page(kit, home, router, calls);
}

/// The call requests `startCall` and the random action hand to the call bloc.
List<StartCallRequest> _recordCallRequests(_Page page) {
  final requests = <StartCallRequest>[];
  final sub = page.calls.bloc.stream.listen((state) {
    if (state is ActiveCallPreparing) requests.add(state.request);
  });
  addTearDown(sub.cancel);
  return requests;
}

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

Future<void> _show(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// A count of the boy's Today's Activity: the number and the short label in
/// the column with [key] (`online`, `likes` or `chats`).
void _expectActivity(String key, String count, String label) {
  final column = find.byKey(ValueKey('home-activity-$key'));
  expect(column, findsOneWidget, reason: key);
  expect(
    find.descendant(of: column, matching: find.text(count)),
    findsOneWidget,
    reason: '$key count',
  );
  expect(
    find.descendant(of: column, matching: find.text(label)),
    findsOneWidget,
    reason: '$key label',
  );
}

/// The photo of the member with [key] in the active strip.
Finder _photoOf(String key) => find.descendant(
  of: find.byKey(ValueKey('home-active-$key')),
  matching: find.byType(MemberPhoto),
);

/// The girl's interest button label for the active card [key]: its text as
/// a pill, or its tooltip as the round heart a narrow card falls back to.
String? _interestLabel(WidgetTester tester, String key) {
  final button = find.byKey(ValueKey('home-interest-$key'));
  final widget = tester.widget(button);
  if (widget is IconButton) return widget.tooltip;
  return tester
      .widget<Text>(find.descendant(of: button, matching: find.byType(Text)))
      .data;
}

/// The placeholder cards the loading strip draws as bones.
final _placeholderCards = find.byWidgetPredicate(
  (widget) =>
      widget is BoyActiveCard &&
      widget.profile.profileKey.startsWith('placeholder-'),
);

void main() {
  group('boy', () {
    testWidgets('sections follow the website order', (tester) async {
      await _pump(tester, setup: (home) => home.featured = featuredJson());
      final order = [
        find.text('Good to see you, Asha!'),
        find.text('Active Girls'),
        find.text('Random Video Calls'),
        find.text('YOUR DAILY MOMENT'),
        find.text('Stories'),
        find.text('Featured Spotlight'),
        find.text('Liked you'),
      ];
      for (final finder in order) {
        expect(finder, findsOneWidget);
      }
      final tops = [for (final finder in order) _top(tester, finder)];
      expect(tops, orderedEquals([...tops]..sort()));
    });

    testWidgets('shows the exact website texts', (tester) async {
      await _pump(tester);
      for (final text in [
        'YOUR VIDEO DATING COMMUNITY',
        'Good to see you, Asha!',
        'Meet new people, start a video call, chat, and make real connections.',
        'Start Random Call',
        'Explore People',
        'Today’s Activity',
        'Girls Online',
        'Liked You',
        'Unread Chats',
        'Activity from your community',
        'NOW ONLINE · LIVE',
        'Active Girls',
        'Explore adult members who are online now.',
        '7 active now',
        'View all online',
        'Online',
        '✦ EXPLORE A SURPRISE CONNECTION',
        'Random Video Calls',
        'Get a surprise suggestion from active profiles and start a spontaneous video call.',
        'Verified profiles matched to your balance',
        'Find Random Call',
        'YOUR DAILY MOMENT',
        'Liked you',
        'People who liked you or showed interest in you.',
        '1 person',
        'View all likes',
        '♥ Liked you',
        'FEATURED SPOTLIGHT',
        'Your Moment in the Spotlight',
        'Feature your profile and get noticed by more people.',
        'Get Featured',
      ]) {
        await _show(tester, find.text(text));
        expect(find.text(text), findsWidgets, reason: text);
      }
      // The member's name and age are separate texts.
      await _show(tester, findProfileTitle('Ana', 24));
      expect(findProfileTitle('Ana', 24), findsWidgets);
    });

    testWidgets('a single unread chat is singular', (tester) async {
      await _pump(tester, setup: (home) => home.shell.unreadChats = 1);
      _expectActivity('chats', '1', 'Unread Chat');
    });

    testWidgets('the removed cards are gone', (tester) async {
      await _pump(tester);
      for (final text in [
        'Your posts',
        'Daily goal',
        'Your level',
        'Your coin balance',
        'Buy coins',
        'Your account activity',
        'YOUR ACCOUNT',
        'You appear online',
        'Active users',
      ]) {
        expect(find.textContaining(text), findsNothing, reason: text);
      }
      expect(find.byType(Switch), findsNothing);
    });

    testWidgets('the hero rows open Online, Likes and Messages', (
      tester,
    ) async {
      final page = await _pump(tester);
      Future<void> check(Finder target, String stub) async {
        await _tap(tester, target);
        expect(find.text(stub), findsOneWidget);
        page.router.go(AppRoutes.home);
        await tester.pumpAndSettle();
      }

      _expectActivity('online', '7', 'Girls Online');
      _expectActivity('likes', '1', 'Liked You');
      _expectActivity('chats', '3', 'Unread Chats');
      await check(
        find.byKey(const ValueKey('home-activity-online')),
        'page-explore',
      );
      await check(
        find.byKey(const ValueKey('home-activity-likes')),
        'page-likes',
      );
      await check(
        find.byKey(const ValueKey('home-activity-chats')),
        'page-chats',
      );
      await check(find.text('Explore People'), 'page-explore');
    });

    testWidgets('View all online opens /online', (tester) async {
      final page = await _pump(tester);
      await _tap(tester, find.text('View all online'));
      expect(find.text('page-online'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.online);
    });

    testWidgets('View all online is hidden when nobody is online', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home) {
          home.active = [];
          home.online = 0;
        },
      );
      expect(find.text('0 active now'), findsOneWidget);
      expect(find.text('View all online'), findsNothing);
    });

    testWidgets('the empty strip says so and Check again reloads', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) {
          home.active = [];
          home.online = 0;
        },
      );
      expect(find.text('A QUIET MOMENT'), findsOneWidget);
      expect(find.text('No eligible profiles are online'), findsOneWidget);
      expect(
        find.text('Adult members appear here when they’re online.'),
        findsOneWidget,
      );
      page.home.active = [activeJson('k1', id: 9)];
      page.home.online = 1;
      await _tap(tester, find.text('Check again'));
      expect(findProfileTitle('Ana', 24), findsOneWidget);
      expect(find.text('1 active now'), findsOneWidget);
    });

    testWidgets('the strip asks for at most 20 members', (tester) async {
      final page = await _pump(tester);
      final request = page.kit.adapter
          .sent('GET', '/home/active-profiles')
          .first;
      expect(request.uri.queryParameters['limit'], '20');
    });

    testWidgets('members follow realtime changes', (tester) async {
      final page = await _pump(tester);
      page.home.active = [
        activeJson('k1', id: 9),
        activeJson('k2', id: 10, name: 'Mira', age: 26),
      ];
      page.home.online = 8;
      page.kit.pushUpdate(['home']);
      await letRealtimeArrive(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-active-k2')),
          matching: findProfileTitle('Mira', 26),
        ),
        findsOneWidget,
      );
      expect(find.text('8 active now'), findsOneWidget);
      _expectActivity('online', '8', 'Girls Online');
    });

    testWidgets('a girl card offers like, video, audio and chat', (
      tester,
    ) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      await _show(tester, find.byKey(const ValueKey('home-video-k1')));
      await tester.tap(find.byKey(const ValueKey('home-video-k1')));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests.single.target.profileKey, 'k1');
      expect(requests.single.type, CallType.video);
      expect(requests.single.rate, 9);
      expect(requests.single.free, isFalse);
      expect(requests.single.peerName, 'Ana');
      expect(find.byKey(const ValueKey('home-audio-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-chat-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-like-k1')), findsOneWidget);
    });

    testWidgets('only the offered actions show; a free host calls free', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.active = [
          activeJson('k1', id: 9, audio: false, chat: false, paid: false),
        ],
      );
      expect(find.byKey(const ValueKey('home-audio-k1')), findsNothing);
      expect(find.byKey(const ValueKey('home-chat-k1')), findsNothing);
      final requests = _recordCallRequests(page);
      await _show(tester, find.byKey(const ValueKey('home-video-k1')));
      await tester.tap(find.byKey(const ValueKey('home-video-k1')));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests.single.rate, isNull);
      expect(requests.single.free, isTrue);
    });

    testWidgets('chat opens the conversation; no id means no chat or profile', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.active = [
          activeJson('k1', id: 9),
          activeJson('k2', name: 'Mira', age: 26),
        ],
      );
      // Mira has no id: her photo and chat do nothing.
      await tester.tap(_photoOf('k2'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('page-member'), findsNothing);
      final chat = tester.widget<IconButton>(
        find.byKey(const ValueKey('home-chat-k2')),
      );
      expect(chat.onPressed, isNull);

      await tester.tap(_photoOf('k1'));
      await tester.pumpAndSettle();
      expect(find.text('page-member'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.memberProfileFor(9));
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      await _tap(tester, find.byKey(const ValueKey('home-chat-k1')));
      expect(find.text('page-thread'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.threadFor('new'));
    });

    testWidgets('the heart likes a girl and a refusal puts it back', (
      tester,
    ) async {
      final page = await _pump(tester);
      await _tap(tester, find.byKey(const ValueKey('home-like-k1')));
      expect(
        page.kit.adapter
            .sent('PUT', '/home/active-profiles/k1/like')
            .single
            .json,
        {'active': true},
      );
      expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
      // The server accepted the like: a boy sees it confirmed.
      expect(find.text('You liked Ana.'), findsOneWidget);
      await settleToasts(tester);

      page.home.failLike = true;
      await _tap(tester, find.byKey(const ValueKey('home-like-k1')));
      expect(find.text('Not allowed.'), findsOneWidget);
      // The refused unlike leaves the heart on.
      expect(find.byIcon(Icons.favorite_rounded), findsWidgets);
      await settleToasts(tester);
    });

    testWidgets('pull to refresh keeps the content and reloads', (
      tester,
    ) async {
      final page = await _pump(tester);
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles'),
        hasLength(1),
      );
      page.home.active = [
        activeJson('k1', id: 9),
        activeJson('k2', id: 10, name: 'Mira', age: 26),
      ];
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 400),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      // No skeletons while the page refreshes: the content stays.
      expect(_placeholderCards, findsNothing);
      expect(findProfileTitle('Ana', 24), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('home-active-k2')),
          matching: findProfileTitle('Mira', 26),
        ),
        findsOneWidget,
      );
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles'),
        hasLength(2),
      );
      expect(
        page.kit.adapter.sent('GET', '/home/likes-received'),
        hasLength(2),
      );
      expect(page.kit.adapter.sent('GET', '/home/stories'), hasLength(2));
    });

    testWidgets('a failed refresh keeps every section on screen', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.featured = featuredJson(),
      );
      page.home
        ..failActive = FakeResponse.json(500, {'message': 'Boom.'})
        ..failLikes = FakeResponse.json(500, {'message': 'Boom.'});
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(findProfileTitle('Ana', 24), findsOneWidget);
      expect(find.byKey(const ValueKey('home-active-k2')), findsNothing);
      expect(find.text('Active profiles could not be loaded.'), findsNothing);
      expect(find.text('Likes could not be loaded.'), findsNothing);
      expect(find.textContaining('Riya, 25'), findsOneWidget);
    });
  });

  group('random call banner', () {
    for (final text in const [
      'Random Video Calls',
      '✦ EXPLORE A SURPRISE CONNECTION',
      'Get a surprise suggestion from active profiles and start a spontaneous video call.',
      'Verified profiles matched to your balance',
    ]) {
      testWidgets('tapping "$text" starts one random call', (tester) async {
        final page = await _pump(tester);
        final requests = _recordCallRequests(page);
        await _show(tester, find.text(text));
        await tester.tap(find.text(text));
        await tester.pump(tick);
        await tester.pump(tick);
        expect(requests, hasLength(1));
        expect(requests.single.target.random, isTrue);
      });
    }

    testWidgets('tapping the banner icon starts one random call', (
      tester,
    ) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      final icon = find.descendant(
        of: find.byKey(const ValueKey('home-random-banner')),
        matching: find.byIcon(Icons.videocam_rounded),
      );
      await _show(tester, icon.first);
      await tester.tap(icon.first);
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests, hasLength(1));
    });

    testWidgets('the button inside does not start a second call', (
      tester,
    ) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      await _show(tester, find.text('Find Random Call'));
      await tester.tap(find.text('Find Random Call'));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests, hasLength(1));
    });

    testWidgets('a double tap starts one call', (tester) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      await _show(tester, find.text('Random Video Calls'));
      await tester.tap(find.text('Random Video Calls'));
      await tester.tap(find.text('Random Video Calls'));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests, hasLength(1));
    });

    testWidgets('the hero Start Random Call starts it too', (tester) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      await _show(tester, find.text('Start Random Call'));
      await tester.tap(find.text('Start Random Call'));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests, hasLength(1));
      expect(requests.single.target.random, isTrue);
    });
  });

  group('girl', () {
    testWidgets('sees Active Boys, no banner and no random call', (
      tester,
    ) async {
      await _pump(tester, role: 'girl');
      expect(find.text('Good to see you, Asha!'), findsOneWidget);
      expect(find.text('Active Boys'), findsOneWidget);
      expect(find.text('Active Girls'), findsNothing);
      expect(find.text('7 Boys Online'), findsOneWidget);
      expect(find.text('Random Video Calls'), findsNothing);
      expect(find.text('Start Random Call'), findsNothing);
      expect(find.text('Find Random Call'), findsNothing);
      // No Spotlight promotion either: the team picks the featured girls.
      expect(find.text('Your Moment in the Spotlight'), findsNothing);
    });

    testWidgets('has no Explore button; the online row opens Online now', (
      tester,
    ) async {
      final page = await _pump(tester, role: 'girl');
      expect(find.text('Explore People'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('home-activity-online')));
      expect(find.text('page-online'), findsOneWidget);
      expect(find.text('page-explore'), findsNothing);
      expect(page.router.state.uri.path, AppRoutes.online);
    });

    testWidgets('sections follow the website order', (tester) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.featured = featuredJson(),
      );
      final order = [
        find.text('Good to see you, Asha!'),
        find.text('Active Boys'),
        find.text('Stories'),
        find.text('Featured Spotlight'),
        find.text('Liked you'),
      ];
      final tops = [for (final finder in order) _top(tester, finder)];
      expect(tops, orderedEquals([...tops]..sort()));
    });

    testWidgets('sends and withdraws interest through the like endpoint', (
      tester,
    ) async {
      final page = await _pump(tester, role: 'girl');
      expect(_interestLabel(tester, 'k1'), 'Interest');
      expect(find.byKey(const ValueKey('home-video-k1')), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('home-interest-k1')));
      expect(
        page.kit.adapter
            .sent('PUT', '/home/active-profiles/k1/like')
            .single
            .json,
        {'active': true},
      );
      expect(_interestLabel(tester, 'k1'), 'Interested');
      expect(find.text('Interest sent to Ana.'), findsOneWidget);
      await settleToasts(tester);

      await _tap(tester, find.byKey(const ValueKey('home-interest-k1')));
      expect(
        page.kit.adapter.sent('PUT', '/home/active-profiles/k1/like').last.json,
        {'active': false},
      );
      expect(_interestLabel(tester, 'k1'), 'Interest');
      expect(find.text('Interest withdrawn.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused interest reverts the button and says why', (
      tester,
    ) async {
      await _pump(tester, role: 'girl', setup: (home) => home.failLike = true);
      await _tap(tester, find.byKey(const ValueKey('home-interest-k1')));
      expect(_interestLabel(tester, 'k1'), 'Interest');
      expect(find.text('Not allowed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('chat is the only contact on a boy card', (tester) async {
      await _pump(tester, role: 'girl');
      expect(find.byKey(const ValueKey('home-chat-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-audio-k1')), findsNothing);
    });
  });

  group('active strip', () {
    for (final size in const [Size(320, 640), Size(411, 891)]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        for (final role in const ['boy', 'girl']) {
          testWidgets(
            'has no overflow: $role ${size.width.toInt()}x${size.height.toInt()} '
            'text x$scale',
            (tester) async {
              await _pump(
                tester,
                role: role,
                size: size,
                textScale: scale,
                setup: (home) => home.active = [
                  activeJson('k1', id: 9, name: 'Alexandrina Montgomery-Smith'),
                  activeJson('k2', id: 10, name: 'Mira', age: null),
                  activeJson('k3', id: 11, name: 'Zoe', liked: true),
                ],
              );
              expect(tester.takeException(), isNull);
              final tile = find.byKey(const ValueKey('home-active-k1'));
              expect(tile, findsOneWidget);
              // The strip is as tall as its content needs at this text scale.
              final strip = find.descendant(
                of: find.byType(
                  role == 'boy' ? BoyHomeActiveSection : HomeActiveSection,
                ),
                matching: find.byType(ListView),
              );
              expect(
                tester.getSize(strip).height,
                role == 'boy'
                    ? BoyActiveStrip.height(
                        tester.element(strip),
                        tester.getSize(tile).width,
                      )
                    : ActiveStrip.height(tester.element(strip)),
              );
              expect(tester.getSize(tile).height, tester.getSize(strip).height);
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  });

  group('interest label at large text', () {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('never clips or shrinks the label at x$scale', (
        tester,
      ) async {
        await _pump(
          tester,
          role: 'girl',
          size: const Size(320, 640),
          textScale: scale,
          setup: (home) => home.active = [activeJson('k1', id: 9)],
        );
        expect(tester.takeException(), isNull);
        final button = find.byKey(const ValueKey('home-interest-k1'));
        expect(button, findsOneWidget);
        expect(
          find.descendant(of: button, matching: find.byType(FittedBox)),
          findsNothing,
        );
        // Either a pill whose one full-size line fits, or (too narrow for
        // the label) a round heart that carries it as its tooltip.
        expect(_interestLabel(tester, 'k1'), 'Interest');
        final label = find.descendant(of: button, matching: find.byType(Text));
        if (label.evaluate().isNotEmpty) {
          expect(tester.widget<Text>(label).maxLines, 1);
          expect(
            tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
            isFalse,
          );
        } else {
          expect(tester.getSize(button), const Size(48, 48));
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('sections load and fail on their own', () {
    testWidgets('a section shows its skeleton while it loads', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final kit = ModuleTestKit();
      final home = HomeKit(kit);
      final gate = Completer<FakeResponse>();
      kit.adapter.on('GET', '/home/active-profiles', (_) => gate.future);
      final bloc = home.homeBloc()..add(const HomeStarted());
      final rail = home.railBloc()..add(const StoriesRailStarted());
      final calls = CallHarness();
      useTallScreen(tester);
      addTearDown(() async {
        unawaited(bloc.close());
        unawaited(rail.close());
        await calls.close(tester);
        await home.dispose();
        await kit.dispose();
      });
      await pumpRouted(
        tester,
        mediaAuth: home.mediaAuth,
        initial: AppRoutes.home,
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider<HomeBloc>.value(value: bloc),
                BlocProvider<StoriesRailBloc>.value(value: rail),
                BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
              ],
              child: const Scaffold(body: HomePage()),
            ),
          ),
        ],
      );
      // The rest of the page is there while the strip still loads.
      expect(_placeholderCards, findsWidgets);
      final skeletonHeight = tester.getSize(_placeholderCards.first).height;
      expect(find.text('Active Girls'), findsOneWidget);
      expect(find.text('Liked you'), findsOneWidget);
      expect(find.byKey(const ValueKey('home-active-k2')), findsNothing);
      gate.complete(
        FakeResponse.json(200, {
          'data': [activeJson('k1', id: 9)],
          'online_count': 1,
        }),
      );
      await tester.pumpAndSettle();
      expect(_placeholderCards, findsNothing);
      expect(findProfileTitle('Ana', 24), findsOneWidget);
      // The loading strip is as tall as the loaded one: nothing jumps.
      expect(tester.getSize(find.byType(BoyActiveCard)).height, skeletonHeight);
    });

    testWidgets('one failing section does not blank the page', (tester) async {
      final page = await _pump(
        tester,
        setup: (home) {
          home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
          home.failLikes = FakeResponse.json(500, {'message': 'Boom.'});
          home.failFeatured = true;
          home.failSettings = true;
        },
      );
      expect(find.text('Good to see you, Asha!'), findsOneWidget);
      expect(find.text('Active profiles could not be loaded.'), findsOneWidget);
      expect(find.text('Likes could not be loaded.'), findsOneWidget);
      expect(find.text('Try again'), findsNWidgets(2));
      // The hero shows a dash for what failed and the rest as usual.
      _expectActivity('online', '–', 'Girls Online');
      _expectActivity('likes', '–', 'Liked You');
      _expectActivity('chats', '3', 'Unread Chats');
      // The Spotlight leaves itself out, like the website.
      expect(find.text('Featured Spotlight'), findsNothing);
      expect(find.text('Your Moment in the Spotlight'), findsNothing);
      // Stories and the random call banner are unaffected.
      expect(find.text('Stories'), findsOneWidget);
      expect(find.text('Random Video Calls'), findsOneWidget);

      // Retry on the strip recovers it on its own.
      page.home.failActive = null;
      await _tap(tester, find.text('Try again'));
      expect(findProfileTitle('Ana', 24), findsOneWidget);
      expect(find.text('Active profiles could not be loaded.'), findsNothing);
      expect(find.text('Likes could not be loaded.'), findsOneWidget);

      page.home.failLikes = null;
      await _tap(tester, find.text('Try again'));
      expect(find.text('Likes could not be loaded.'), findsNothing);
      expect(findProfileTitle('Mira', 26), findsOneWidget);
    });

    testWidgets('a profile that fails to load shows an error with Retry', (
      tester,
    ) async {
      var fail = true;
      final page = await _pump(
        tester,
        setup: (home) => home.kit.adapter.on('GET', '/auth/me', (_) {
          if (fail) return FakeResponse.json(500, {'message': 'Boom.'});
          return FakeResponse.json(200, {
            'user': {
              'id': 1,
              'name': 'Asha Rao',
              'email': null,
              'profile_type': 'boy',
              'date_of_birth': '1998-04-02',
              'city': 'Mumbai',
              'photo': null,
              'notifications_enabled': true,
            },
          });
        }),
      );
      expect(find.text('Boom.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Good to see you, Asha!'), findsOneWidget);
      expect(page.kit.adapter.sent('GET', '/auth/me'), hasLength(2));
    });
  });

  group('liked you', () {
    testWidgets('shows the reasons, the total and opens a profile', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) {
          home.likes = [
            likeJson(21, 'Mira', interestedInYou: true),
            likeJson(22, 'Dev', likedYou: false, interestedInYou: true),
            likeJson(23, 'Sam', likedBack: true),
          ];
          home.likesTotal = 9;
        },
      );
      expect(find.text('9 people'), findsOneWidget);
      _expectActivity('likes', '9', 'Liked You');
      expect(find.text('♥ Liked you · Interested'), findsOneWidget);
      expect(find.text('✦ Interested in you'), findsOneWidget);
      expect(find.text('♥ Mutual like'), findsOneWidget);
      expect(findProfileTitle('Mira', 26), findsWidgets);
      expect(
        page.kit.adapter.sent('GET', '/home/likes-received').single.uri.query,
        contains('per_page=6'),
      );
      await _tap(tester, findProfileTitle('Dev', 26));
      expect(find.text('page-member'), findsOneWidget);
    });

    testWidgets('View all likes opens /likes', (tester) async {
      final page = await _pump(tester);
      await _tap(tester, find.text('View all likes'));
      expect(find.text('page-likes'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.likes);
    });

    testWidgets('an empty list says so and hides the link', (tester) async {
      await _pump(tester, setup: (home) => home.likes = []);
      expect(
        find.text(
          'When someone likes you or shows interest in you, they’ll appear here.',
        ),
        findsOneWidget,
      );
      expect(find.text('0 people'), findsOneWidget);
      expect(find.text('View all likes'), findsNothing);
    });

    testWidgets('follows realtime like changes', (tester) async {
      final page = await _pump(tester);
      page.home.likes = [likeJson(21, 'Mira'), likeJson(24, 'Kabir')];
      page.kit.pushUpdate(['likes']);
      await letRealtimeArrive(tester);
      expect(find.text('2 people'), findsOneWidget);
      expect(findProfileTitle('Kabir', 26), findsOneWidget);
    });
  });

  group('spotlight', () {
    testWidgets('a boy sees the featured member and can call', (tester) async {
      final page = await _pump(
        tester,
        setup: (home) {
          home.featured = featuredJson();
          home.roleOfFeatured = 'girl';
        },
      );
      final requests = _recordCallRequests(page);
      for (final text in [
        'Featured Spotlight',
        'Today',
        'TODAY',
        '3',
        'Dec',
        'Goa',
        'Online now',
        '“Sunsets and long walks.”',
        'Music',
        'Travel',
        'Food',
        'Video Call',
        'Chat now',
        'Get featured for a day',
      ]) {
        await _show(tester, find.text(text));
        expect(find.text(text), findsWidgets, reason: text);
      }
      // At most three interests.
      expect(find.text('Hiking'), findsNothing);
      // The featured member replaces the promotion.
      expect(find.text('Your Moment in the Spotlight'), findsNothing);

      await _show(tester, find.text('Video Call'));
      await tester.tap(find.text('Video Call'));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests.single.target.calleeId, 5);
      expect(requests.single.type, CallType.video);
    });

    testWidgets('Chat now opens the conversation with the featured member', (
      tester,
    ) async {
      await _pump(tester, setup: (home) => home.featured = featuredJson());
      await _tap(tester, find.text('Chat now'));
      expect(find.text('page-thread'), findsOneWidget);
    });

    testWidgets('an offline featured member is just a featured member', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home) => home.featured = featuredJson(online: false),
      );
      expect(find.text('Featured member'), findsOneWidget);
      expect(find.text('Online now'), findsNothing);
    });

    testWidgets('a girl sends and withdraws interest in the featured boy', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.featured = featuredJson(),
      );
      expect(find.text('Video Call'), findsNothing);
      expect(find.text('Get featured for a day'), findsNothing);
      await _tap(tester, find.text('Send interest'));
      expect(page.kit.adapter.sent('PUT', '/home/interactions/5').single.json, {
        'type': 'interest',
        'active': true,
      });
      expect(find.text('Interested'), findsWidgets);
      await settleToasts(tester);
      await _tap(tester, find.text('Interested').last);
      expect(page.kit.adapter.sent('PUT', '/home/interactions/5').last.json, {
        'type': 'interest',
        'active': false,
      });
      expect(find.text('Send interest'), findsOneWidget);
      await settleToasts(tester);
    });

    group('girl Featured buttons', () {
      Finder interest() =>
          find.widgetWithText(AppOutlineButton, 'Send interest');
      Finder chat() => find.widgetWithText(AppOutlineButton, 'Chat now');

      Future<void> pumpFeatured(
        WidgetTester tester, {
        double width = 414,
        double scale = 1,
      }) async {
        await _pump(
          tester,
          role: 'girl',
          size: Size(width, 3000),
          textScale: scale,
          setup: (home) => home.featured = featuredJson(),
        );
        await tester.ensureVisible(interest().first);
        await tester.pumpAndSettle();
      }

      testWidgets('sit side by side with equal widths at a normal width', (
        tester,
      ) async {
        await pumpFeatured(tester);
        final a = tester.getRect(interest());
        final b = tester.getRect(chat());
        expect(a.top, b.top);
        expect(a.height, b.height);
        expect(a.width, b.width);
        expect(a.right, lessThan(b.left));
        final shared = find.ancestor(
          of: interest(),
          matching: find.byWidgetPredicate(
            (widget) => widget is Row && widget.children.length == 3,
          ),
        );
        expect(
          find.descendant(of: shared.first, matching: chat()),
          findsOneWidget,
        );
      });

      testWidgets('stack in a column below 300 wide', (tester) async {
        await pumpFeatured(tester, width: 280);
        final a = tester.getRect(interest());
        final b = tester.getRect(chat());
        expect(a.top, lessThan(b.top));
        expect(a.left, b.left);
        expect(a.width, b.width);
      });

      testWidgets('stack in a column above 1.3x text', (tester) async {
        await pumpFeatured(tester, scale: 1.4);
        final a = tester.getRect(interest());
        final b = tester.getRect(chat());
        expect(a.top, lessThan(b.top));
        expect(a.width, b.width);
      });
    });

    testWidgets('Today\'s Activity chats use the lucide message icon', (
      tester,
    ) async {
      for (final role in ['boy', 'girl']) {
        await _pump(tester, role: role);
        expect(
          find.descendant(
            of: find.byKey(const ValueKey('home-activity-chats')),
            matching: find.byIcon(LucideIcons.messageCircle),
          ),
          findsOneWidget,
          reason: role,
        );
        expect(find.byIcon(Icons.chat_bubble_outline_rounded), findsNothing);
      }
    });

    testWidgets('a changed featured member does not inherit the old state', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        role: 'girl',
        setup: (home) {
          home.featured = featuredJson();
          home.featuredInterestSent = true;
        },
      );
      expect(find.text('Interested'), findsWidgets);
      // Another member is featured now and their detail cannot be loaded.
      page.home.featured = featuredJson(id: 6, name: 'Dev');
      page.kit.adapter
        ..reply('GET', '/home/profiles/6', 500, {'message': 'Boom.'})
        ..reply('PUT', '/home/interactions/6', 200, {'active': true});
      page.kit.pushUpdate(['spotlight']);
      await letRealtimeArrive(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('Dev'), findsWidgets);
      expect(find.text('Interested'), findsNothing);
      await _tap(tester, find.text('Send interest'));
      expect(page.kit.adapter.sent('PUT', '/home/interactions/6').single.json, {
        'type': 'interest',
        'active': true,
      });
      expect(page.kit.adapter.sent('PUT', '/home/interactions/5'), isEmpty);
      await settleToasts(tester);
    });

    testWidgets('a girl who already showed interest sees Interested', (
      tester,
    ) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) {
          home.featured = featuredJson();
          home.featuredInterestSent = true;
        },
      );
      expect(find.text('Interested'), findsWidgets);
      expect(find.text('Send interest'), findsNothing);
    });

    testWidgets('interest shown elsewhere reaches the featured card live', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.featured = featuredJson(),
      );
      expect(find.text('Send interest'), findsWidgets);
      // She showed interest from a listing or the profile page.
      page.home.featuredInterestSent = true;
      page.kit.pushUpdate(['profiles', 'likes']);
      await letRealtimeArrive(tester);
      expect(find.text('Interested'), findsWidgets);
      expect(find.text('Send interest'), findsNothing);
    });

    testWidgets('a booking for today says the member is in the Spotlight', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.bookings = [
          bookingJson(['2026-12-03']),
        ],
      );
      expect(find.text('YOUR FEATURED SPOTLIGHT'), findsOneWidget);
      expect(find.text("You're in the Spotlight!"), findsOneWidget);
      expect(
        find.text('Your profile is featured today. Booking SPL-9.'),
        findsOneWidget,
      );
      expect(find.text('Your Moment in the Spotlight'), findsNothing);
      await _tap(tester, find.text('Manage Spotlight'));
      expect(find.text('page-spotlight'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.spotlight);
    });

    testWidgets('a later booking is scheduled and can be viewed', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home) => home.bookings = [
          bookingJson(['2026-12-05', '2026-12-06']),
          bookingJson(['2026-12-20'], status: 'cancelled'),
        ],
      );
      expect(find.text('Your Spotlight Is Scheduled'), findsOneWidget);
      expect(
        find.text('Your profile will be featured on 2026-12-05, 2026-12-06.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('View Booking'));
      expect(find.text('page-spotlight'), findsOneWidget);
    });

    testWidgets('a girl sees her booking read-only', (tester) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.bookings = [
          bookingJson(['2026-12-03']),
        ],
      );
      expect(find.text("You're in the Spotlight!"), findsOneWidget);
      expect(find.text("You're featured today"), findsOneWidget);
      expect(find.text('Manage Spotlight'), findsNothing);
      expect(find.text('View Booking'), findsNothing);
    });

    testWidgets('the promotion opens the Spotlight page', (tester) async {
      final page = await _pump(tester);
      await _tap(tester, find.text('Get Featured'));
      expect(find.text('page-spotlight'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.spotlight);
    });

    testWidgets('closed bookings show the unavailable note', (tester) async {
      await _pump(tester, setup: (home) => home.spotlightEnabled = false);
      expect(find.text('Bookings temporarily unavailable'), findsOneWidget);
      expect(find.text('Get Featured'), findsNothing);
    });

    testWidgets('a hidden calendar or can_book false shows no promotion', (
      tester,
    ) async {
      await _pump(tester, setup: (home) => home.canBook = false);
      expect(find.text('Your Moment in the Spotlight'), findsNothing);
    });
  });

  group('HomeBloc', () {
    late ModuleTestKit kit;
    late HomeKit home;
    late HomeBloc bloc;

    setUp(() {
      kit = ModuleTestKit();
      home = HomeKit(kit);
      bloc = home.homeBloc();
    });

    tearDown(() async {
      await bloc.close();
      await home.dispose();
      await kit.dispose();
    });

    test('loads the profile and every section', () async {
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) =>
                    s is HomeLoaded &&
                    s.active is HomeSectionReady &&
                    s.likes is HomeSectionReady &&
                    s.unread is HomeSectionReady &&
                    s.spotlight is HomeSectionReady,
              )
              as HomeLoaded;
      expect(loaded.profile.name, 'Asha Rao');
      expect((loaded.unread as HomeSectionReady<int>).value, 3);
      expect(loaded.pendingLikes, isEmpty);
    });

    test('a failed section does not fail the page', () async {
      home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) => s is HomeLoaded && s.active is HomeSectionFailed,
              )
              as HomeLoaded;
      expect(
        (loaded.active as HomeSectionFailed).failure.serverMessage,
        'Boom.',
      );
    });

    test('toggling a like twice quickly sends one request', () async {
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) => s is HomeLoaded && s.active is HomeSectionReady,
              )
              as HomeLoaded;
      final person = (loaded.active as HomeSectionReady<ActiveProfiles>)
          .value
          .profiles
          .single;
      bloc
        ..add(HomeLikeToggled(person))
        ..add(HomeLikeToggled(person));
      await bloc.stream.firstWhere(
        (s) =>
            s is HomeLoaded &&
            s.pendingLikes.isEmpty &&
            (s.active as HomeSectionReady<ActiveProfiles>)
                .value
                .profiles
                .single
                .liked,
      );
      expect(
        kit.adapter.sent('PUT', '/home/active-profiles/k1/like'),
        hasLength(1),
      );
    });
  });

  group('first load fails', () {
    testWidgets('no connection shows Network Not Available and Retry reloads', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.kit.adapter.on(
          'GET',
          '/auth/me',
          (_) => throw const SocketException('down'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NetworkUnavailableView), findsOneWidget);
      expect(find.byType(ErrorNote), findsNothing);
      expect(find.text(appText.networkUnavailableMessage), findsOneWidget);

      final before = page.kit.adapter.sent('GET', '/auth/me').length;
      await tester.tap(find.text(appText.commonActionRetry));
      await tester.pumpAndSettle();
      expect(
        page.kit.adapter.sent('GET', '/auth/me').length,
        greaterThan(before),
      );
    });

    testWidgets('a server error still shows the ErrorNote', (tester) async {
      await _pump(
        tester,
        setup: (home) => home.kit.adapter.on(
          'GET',
          '/auth/me',
          (_) => FakeResponse.json(500, {'message': 'Boom.'}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NetworkUnavailableView), findsNothing);
      expect(find.byType(ErrorNote), findsOneWidget);
      expect(find.text(appText.homeLoadFailed), findsOneWidget);
    });
  });
}
