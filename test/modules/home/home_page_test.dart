// Home page tests. Ports of the HomeScreen group of test/stories_test.dart:
//  - 'renders active members, stories, profile and honest empty states'
//      -> 'boy: renders members, stories, profile and honest placeholder cards'
//  - 'shows error states for members and stories'
//      -> 'shows error states for members and stories with Retry'
//  - 'Connect on an active member places a call by profile key'
//      -> 'Connect on an active member places a call by profile key'
//  - 'girls send interest to an active boy'
//      -> 'girl: sends interest to an active boy'
//  - 'opens a story, reacts and closes' belongs to the stories module
//      (test/modules/stories/stories_flow_test.dart).
// New: presence sync, balance live, navigation, pull to refresh, bloc states.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/active_member_tile.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

/// The test font is much wider than the real UI font, so dense rows can
/// report overflows that do not happen on a device.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

class _Page {
  _Page(this.kit, this.home, this.router, this.calls);

  final ModuleTestKit kit;
  final HomeKit home;
  final GoRouter router;

  /// The app-scoped call bloc `startCall` talks to, plus every call request
  /// it was asked to place.
  final CallHarness calls;
}

Future<_Page> _pump(
  WidgetTester tester, {
  String role = 'boy',
  void Function(HomeKit home)? setup,
}) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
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
      stubRoute(AppRoutes.calls, 'page-calls'),
      stubRoute(AppRoutes.wallet, 'page-wallet'),
      stubRoute(AppRoutes.editProfile, 'page-edit-profile'),
      stubRoute(AppRoutes.discover, 'page-discover'),
      stubRoute(AppRoutes.matches, 'page-matches'),
      stubRoute(AppRoutes.chats, 'page-chats'),
    ],
  );
  return _Page(kit, home, router, calls);
}

/// The call requests `startCall` hands to the call bloc.
List<StartCallRequest> _recordCallRequests(_Page page) {
  final requests = <StartCallRequest>[];
  final sub = page.calls.bloc.stream.listen((state) {
    if (state is ActiveCallPreparing) requests.add(state.request);
  });
  addTearDown(sub.cancel);
  return requests;
}

void main() {
  group('boy', () {
    testWidgets(
      'renders members, stories, profile and honest placeholder cards',
      (tester) async {
        final page = await _pump(
          tester,
          setup: (home) => home.stories.replyStories(
            mine: [storyJson(4, 1, 'Asha Rao', mine: true)],
          ),
        );
        expect(find.text(_en.homeHeaderTitleBoy), findsOneWidget);
        expect(find.text(_en.homeActiveTitleBoy), findsOneWidget);
        expect(find.text(_en.homeActiveOnlineCount(7)), findsOneWidget);
        expect(find.text('Ana, 24'), findsOneWidget);
        expect(find.text(_en.homeActiveRatePerMinute(9)), findsOneWidget);
        expect(find.text(_en.homeActiveConnect), findsOneWidget);
        // Stories rail: the member's own tile and the feed.
        expect(find.text(_en.storiesSectionTitle), findsOneWidget);
        expect(find.text(_en.storiesTileYours), findsOneWidget);
        expect(find.text('Ana'), findsWidgets);
        // Profile, balance and the placeholders that keep their place.
        expect(find.textContaining(RegExp(r'^Asha Rao, \d+$')), findsOneWidget);
        expect(find.text(_en.homeProfileCityBoy('Mumbai')), findsOneWidget);
        expect(find.text(_en.homeBalanceSubtitle(610)), findsOneWidget);
        expect(find.text(_en.homePostsMessage), findsOneWidget);
        expect(find.text(_en.homeGoalMessage), findsOneWidget);
        expect(find.text(_en.homeLevelMessage), findsOneWidget);
        expect(find.text(_en.homeRandomCallTitle), findsOneWidget);
        // The lounge demo is gone; no presence card for boys.
        expect(find.text(_en.homeLiveTitle), findsNothing);
        expect(find.text(_en.homePresenceOnline), findsNothing);
        expect(page.kit.adapter.sent('GET', '/wallet'), isNotEmpty);
      },
    );

    testWidgets('shows honest empty state when no one is online', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home) {
          home.active = [];
          home.online = 0;
        },
      );
      expect(find.text(_en.homeActiveEmptyTitle), findsOneWidget);
      expect(find.text(_en.homeActiveEmptyMessage), findsOneWidget);
    });

    testWidgets('shows error states for members and stories with Retry', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) {
          home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
          home.kit.adapter
            ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
            ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
        },
      );
      expect(find.text(_en.homeActiveUnavailableTitle), findsOneWidget);
      expect(find.text('Boom.'), findsWidgets);
      expect(find.text(_en.storiesSectionUnavailableTitle), findsOneWidget);
      expect(find.text(_en.commonActionRetry), findsNWidgets(2));

      // Retry on the members strip recovers it on its own.
      page.home.failActive = null;
      await tester.tap(find.text(_en.commonActionRetry).first);
      await tester.pumpAndSettle();
      expect(find.text('Ana, 24'), findsOneWidget);
      expect(find.text(_en.homeActiveUnavailableTitle), findsNothing);
    });

    testWidgets('an incomplete profile explains why members are hidden', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home) => home.failActive = FakeResponse.json(403, {
          'message': 'Your profile is incomplete.',
        }),
      );
      expect(find.text(_en.homeActiveProfileIncomplete), findsOneWidget);
    });

    testWidgets('a failed background reload keeps the members on screen', (
      tester,
    ) async {
      final page = await _pump(tester);
      expect(find.text('Ana, 24'), findsOneWidget);
      page.home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
      page.kit.pushUpdate(['explore']);
      await letRealtimeArrive(tester);
      expect(find.text('Ana, 24'), findsOneWidget);
      expect(find.text(_en.homeActiveUnavailableTitle), findsNothing);
    });

    testWidgets('members follow realtime discovery changes', (tester) async {
      final page = await _pump(tester);
      page.home.active = [
        activeJson('k1', id: 9),
        activeJson('k2', id: 10, name: 'Mira', age: 26),
      ];
      page.home.online = 8;
      page.kit.pushUpdate(['home']);
      await letRealtimeArrive(tester);
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text(_en.homeActiveOnlineCount(8)), findsOneWidget);
    });

    testWidgets(
      'a member with an id opens their profile, one without does not',
      (tester) async {
        final page = await _pump(
          tester,
          setup: (home) => home.active = [
            activeJson('k1', id: 9),
            activeJson('k2', name: 'Mira', age: 26),
          ],
        );
        // Mira has no id: her avatar does nothing.
        await tester.tap(_avatarOf('Mira'));
        await tester.pumpAndSettle();
        expect(find.text('page-member'), findsNothing);

        await tester.tap(_avatarOf('Ana'));
        await tester.pumpAndSettle();
        expect(find.text('page-member'), findsOneWidget);
        expect(page.router.state.uri.path, AppRoutes.memberProfileFor(9));
      },
    );

    testWidgets('Connect on an active member places a call by profile key', (
      tester,
    ) async {
      final page = await _pump(tester);
      final requests = _recordCallRequests(page);
      await tester.tap(find.text(_en.homeActiveConnect));
      await tester.pump(tick);
      await tester.pump(tick);
      final request = requests.single;
      expect(request.target.profileKey, 'k1');
      expect(request.target.calleeId, isNull);
      expect(request.type, CallType.video);
      expect(request.peerName, 'Ana');
      expect(request.peerAge, 24);
      expect(request.rate, 9);
      expect(request.free, isFalse);
      // The balance the server reported, only to word the confirmation.
      expect(request.balance, 610);
    });

    testWidgets('Connect falls back to audio and treats no rate as free', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) => home.active = [
          activeJson('k1', id: 9, video: false, audioRate: null),
        ],
      );
      expect(find.text(_en.homeActiveFreeOnline), findsOneWidget);
      final requests = _recordCallRequests(page);
      await tester.tap(find.text(_en.homeActiveConnect));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests.single.type, CallType.audio);
      expect(requests.single.rate, isNull);
      expect(requests.single.free, isTrue);
    });

    testWidgets('Connect is off for a member who takes no calls', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home) =>
            home.active = [activeJson('k1', id: 9, video: false, audio: false)],
      );
      final requests = _recordCallRequests(page);
      await tester.tap(find.text(_en.homeActiveConnect));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(requests, isEmpty);
    });

    testWidgets(
      'the balance follows realtime wallet changes and call reports',
      (tester) async {
        final page = await _pump(tester);
        page.home.shell.balance = 700;
        page.kit.pushUpdate(['wallet']);
        await letRealtimeArrive(tester);
        expect(find.text(_en.homeBalanceSubtitle(700)), findsOneWidget);

        page.home.shell.profile.callActivity.controller.add(
          const CallBalanceReported(120),
        );
        await tester.pumpAndSettle();
        expect(find.text(_en.homeBalanceSubtitle(120)), findsOneWidget);
      },
    );

    testWidgets('an unknown balance shows a dash, never an invented number', (
      tester,
    ) async {
      await _pump(tester, setup: (home) => home.shell.failBalance = true);
      expect(find.text(_en.homeBalanceSubtitle('—')), findsOneWidget);
    });

    testWidgets('cards and shortcuts navigate', (tester) async {
      final page = await _pump(tester);
      Future<void> tapAndCheck(Finder finder, String stub) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
        expect(find.text(stub), findsOneWidget);
        page.router.go(AppRoutes.home);
        await tester.pumpAndSettle();
      }

      await tapAndCheck(
        find.byTooltip(_en.homeRandomCallTooltip),
        'page-calls',
      );
      await tapAndCheck(find.text(_en.homeBalanceTitle), 'page-wallet');
      await tapAndCheck(
        find.textContaining(RegExp(r'^Asha Rao, \d+$')),
        'page-edit-profile',
      );
      await tapAndCheck(find.text(_en.homeQuickBuyCoins), 'page-wallet');
      await tapAndCheck(find.text(_en.commonNavDiscover), 'page-discover');
      await tapAndCheck(find.text(_en.commonNavMatches), 'page-matches');
      await tapAndCheck(find.text(_en.chatScreenTitle), 'page-chats');
    });

    testWidgets('pull to refresh reloads the members and the stories', (
      tester,
    ) async {
      final page = await _pump(tester);
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles'),
        hasLength(1),
      );
      expect(page.kit.adapter.sent('GET', '/home/stories'), hasLength(1));
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles'),
        hasLength(2),
      );
      expect(page.kit.adapter.sent('GET', '/home/stories'), hasLength(2));
    });
  });

  group('girl', () {
    testWidgets('sees active boys, no calls, no balance', (tester) async {
      final page = await _pump(tester, role: 'girl');
      expect(find.text(_en.homeHeaderTitleGirl), findsOneWidget);
      expect(find.text(_en.homeActiveTitleGirl), findsOneWidget);
      expect(find.text(_en.homeActiveOnlineNow), findsOneWidget);
      expect(find.text(_en.homeActiveConnect), findsNothing);
      expect(find.text(_en.homeRandomCallTitle), findsNothing);
      expect(find.text(_en.homeBalanceTitle), findsNothing);
      expect(find.text(_en.homeQuickBuyCoins), findsNothing);
      expect(find.text(_en.homeProfileCityGirl('Mumbai')), findsOneWidget);
      expect(page.kit.adapter.sent('GET', '/wallet'), isEmpty);
    });

    testWidgets('sends interest to an active boy', (tester) async {
      final page = await _pump(tester, role: 'girl');
      expect(find.text(_en.discoveryProfileSendInterest), findsOneWidget);
      await tester.tap(find.text(_en.discoveryProfileSendInterest));
      await tester.pumpAndSettle();
      expect(
        page.kit.adapter
            .sent('PUT', '/home/active-profiles/k1/interest')
            .single
            .json,
        {'active': true},
      );
      expect(find.text(_en.discoveryProfileUndoInterest), findsOneWidget);
      expect(find.text(_en.discoveryToastInterestSent('Ana')), findsOneWidget);
      await settleToasts(tester);

      // And withdraws it again.
      await tester.tap(find.text(_en.discoveryProfileUndoInterest));
      await tester.pumpAndSettle();
      expect(
        page.kit.adapter
            .sent('PUT', '/home/active-profiles/k1/interest')
            .last
            .json,
        {'active': false},
      );
      expect(find.text(_en.discoveryProfileSendInterest), findsOneWidget);
      expect(find.text(_en.discoveryToastInterestWithdrawn), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused interest reverts the button and shows the reason', (
      tester,
    ) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.failInterest = true,
      );
      await tester.tap(find.text(_en.discoveryProfileSendInterest));
      await tester.pumpAndSettle();
      expect(find.text(_en.discoveryProfileSendInterest), findsOneWidget);
      expect(find.text(_en.discoveryProfileUndoInterest), findsNothing);
      expect(find.text('Not allowed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('the presence switch sends PATCH /home/presence', (
      tester,
    ) async {
      final page = await _pump(tester, role: 'girl');
      expect(find.text(_en.homePresenceOnline), findsOneWidget);
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(page.kit.adapter.sent('PATCH', '/home/presence').single.json, {
        'online': false,
      });
      expect(find.text(_en.homePresenceOffline), findsOneWidget);
      expect(find.text(_en.homeToastOffline), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a refused presence change reverts the switch and toasts', (
      tester,
    ) async {
      await _pump(
        tester,
        role: 'girl',
        setup: (home) => home.shell.failPresence = true,
      );
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text(_en.homePresenceOnline), findsOneWidget);
      expect(find.text('Presence is down.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('presence set elsewhere updates the card', (tester) async {
      final page = await _pump(tester, role: 'girl');
      // The header (or Settings) sets the presence: Home follows.
      await tester.runAsync(
        () => page.home.shell.profile.repository.setPresence(false),
      );
      await tester.pumpAndSettle();
      expect(find.text(_en.homePresenceOffline), findsOneWidget);
    });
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
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text(_en.homeHeaderTitleBoy), findsOneWidget);
    expect(page.kit.adapter.sent('GET', '/auth/me'), hasLength(2));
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

    test('loads the profile, the members and the balance', () async {
      final states = <HomeState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) => s is HomeLoaded && s.active != null && s.balance != null,
              )
              as HomeLoaded;
      await sub.cancel();
      expect(states.first, isA<HomeLoading>());
      expect(loaded.profile.name, 'Asha Rao');
      expect(loaded.active!.online, 7);
      expect(loaded.balance, 610);
      expect(loaded.pendingInterest, isEmpty);
    });

    test('a failed members strip does not fail the page', () async {
      home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) => s is HomeLoaded && s.activeFailure != null,
              )
              as HomeLoaded;
      expect(loaded.active, isNull);
      expect(loaded.activeFailure!.serverMessage, 'Boom.');
    });

    test('a failed profile shows HomeFailure, a refresh recovers', () async {
      var fail = true;
      kit.adapter.on('GET', '/auth/me', (_) {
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
      });
      bloc.add(const HomeStarted());
      await bloc.stream.firstWhere((s) => s is HomeFailure);
      fail = false;
      final done = Completer<void>();
      bloc.add(HomeRefreshRequested(done: done));
      await done.future;
      expect(bloc.state, isA<HomeLoaded>());
    });

    test('toggling interest twice quickly sends one request', () async {
      bloc.add(const HomeStarted());
      final loaded =
          await bloc.stream.firstWhere(
                (s) => s is HomeLoaded && s.active != null,
              )
              as HomeLoaded;
      final person = loaded.active!.profiles.single;
      bloc
        ..add(HomeInterestToggled(person))
        ..add(HomeInterestToggled(person));
      await bloc.stream.firstWhere((s) => s is HomeInterestSet);
      expect(
        kit.adapter.sent('PUT', '/home/active-profiles/k1/interest'),
        hasLength(1),
      );
    });
  });
}

/// The avatar of the member named [name] in the strip.
Finder _avatarOf(String name) => find.descendant(
  of: find.byType(ActiveMemberTile),
  matching: find.byWidgetPredicate((w) => w is MemberAvatar && w.name == name),
);
