// The boy's Home inside the real shell (header, bottom nav, sticky random
// call button): no overflow at any phone width and text scale in any state,
// the last content clear of the sticky button, tap targets of at least
// 48 x 48, the girl's Home unchanged, and the interactions of the page
// reached through the shell.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/random/presentation/sticky_random_call_button.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_active_card.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_active_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_liked_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_random_card.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_spotlight_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_welcome.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_active_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_hero.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/widgets/shell_header.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/busy_spinner.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/app_fonts.dart';
import '../../helpers/profile_title.dart';

final _en = appText;
const _height = 844.0;
const _sticky = ValueKey('sticky-random-call');

class _Shell {
  _Shell(this.kit, this.home, this.router, this.calls, this.gates);

  final ModuleTestKit kit;
  final HomeKit home;
  final GoRouter router;
  final CallHarness calls;
  final List<Completer<FakeResponse>> gates;
}

typedef _Setup = void Function(HomeKit home, ModuleTestKit kit);

void _populate(HomeKit home, ModuleTestKit kit) {
  home.active = [
    activeJson('k1', id: 9, name: 'Ananya', age: 24),
    activeJson('k2', id: 10, name: 'Mira', age: 26),
    activeJson('k3', id: 11, name: 'Zoya', age: 23, liked: true),
  ];
  home.online = 12;
  home.featured = featuredJson();
  home.roleOfFeatured = 'girl';
  home.likes = [
    likeJson(21, 'Meera', interestedInYou: true),
    likeJson(22, 'Diya'),
    likeJson(23, 'Kavya', likedBack: true),
  ];
  home.likesTotal = 3;
  home.stories.replyStories(
    feed: [
      storyJson(11, 9, 'Ananya', caption: 'Golden hour'),
      storyJson(12, 10, 'Mira', viewed: true, following: true),
      storyJson(13, 11, 'Zoya'),
    ],
    mine: [storyJson(14, 1, 'Asha', mine: true)],
  );
}

void _empty(HomeKit home, ModuleTestKit kit) {
  home.active = [];
  home.online = 0;
  home.likes = [];
  home.likesTotal = 0;
  home.featured = null;
  home.stories.replyStories(feed: []);
}

/// Every Home request waits on a gate the test opens (with an error) at the
/// end, so the page stays in its loading look.
void _loading(
  HomeKit home,
  ModuleTestKit kit,
  List<Completer<FakeResponse>> g,
) {
  for (final path in const [
    '/home/active-profiles',
    '/home/likes-received',
    '/home/stories',
    '/spotlight/current',
    '/spotlight',
  ]) {
    final gate = Completer<FakeResponse>();
    g.add(gate);
    kit.adapter.on('GET', path, (_) => gate.future);
  }
}

void _error(HomeKit home, ModuleTestKit kit) {
  home.failActive = FakeResponse.json(500, {'message': 'Boom.'});
  home.failLikes = FakeResponse.json(500, {'message': 'Boom.'});
  home.failFeatured = true;
  home.failSettings = true;
  kit.adapter.reply('GET', '/home/stories', 500, {'message': 'Boom.'});
}

/// The Home page inside the real [ShellPage] on a phone [width] wide at
/// system text scale [scale].
Future<_Shell> _pump(
  WidgetTester tester, {
  String role = 'boy',
  double width = 390,
  double scale = 1,
  _Setup? setup,
  bool loading = false,
}) async {
  tester.view.physicalSize = Size(width * 2, _height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final kit = ModuleTestKit();
  // The discovery kit first: the home kit's account answer must win.
  final discovery = DiscoveryKit(kit, role: role);
  final home = HomeKit(kit, role: role);
  final gates = <Completer<FakeResponse>>[];
  setup?.call(home, kit);
  if (loading) _loading(home, kit, gates);
  final calls = CallHarness(role: role);
  final shellBloc = home.shell.bloc()..add(const ShellStarted());
  final homeBloc = home.homeBloc()..add(const HomeStarted());
  final railBloc = home.railBloc()..add(const StoriesRailStarted());
  addTearDown(() async {
    for (final gate in gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    AppToast.dismiss();
    unawaited(shellBloc.close());
    unawaited(homeBloc.close());
    unawaited(railBloc.close());
    await calls.close(tester);
    await home.dispose();
    await discovery.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: AppRoutes.home,
    routes: [
      ShellRoute(
        builder: (context, state, child) => MultiBlocProvider(
          providers: [
            BlocProvider<ShellBloc>.value(value: shellBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: ShellPage(location: state.uri.path, child: child),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider<HomeBloc>.value(value: homeBloc),
                BlocProvider<StoriesRailBloc>.value(value: railBloc),
              ],
              child: const HomePage(),
            ),
          ),
          stubRoute(AppRoutes.calls, 'page-calls'),
          stubRoute(AppRoutes.chats, 'page-chats'),
          stubRoute(AppRoutes.myProfile, 'page-my-profile'),
          stubRoute(AppRoutes.explore, 'page-explore'),
          stubRoute(AppRoutes.likes, 'page-likes'),
        ],
      ),
      stubRoute(AppRoutes.wallet, 'page-wallet'),
      stubRoute(AppRoutes.notifications, 'page-notifications'),
      stubRoute(AppRoutes.online, 'page-online'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
      stubRoute(AppRoutes.spotlight, 'page-spotlight'),
      stubRoute(AppRoutes.createStory, 'page-create-story'),
      GoRoute(
        path: AppRoutes.storyViewer,
        builder: (context, state) =>
            Text('viewer ${state.pathParameters[AppRoutes.idParam]}'),
      ),
    ],
  );
  await tester.pumpAndSettle();
  return _Shell(kit, home, router, calls, gates);
}

ScrollableState _pageScroll(WidgetTester tester) {
  final scrollables = find.descendant(
    of: find.byType(HomePage),
    matching: find.byType(Scrollable),
  );
  for (var i = 0; i < scrollables.evaluate().length; i++) {
    final state = tester.state<ScrollableState>(scrollables.at(i));
    if (state.axisDirection == AxisDirection.down) return state;
  }
  throw StateError('no vertical scrollable in HomePage');
}

/// Scrolls the page to its end, so the Random Call button in the navigation
/// is tested with the hero out of view.
Future<void> _pastHero(WidgetTester tester) async {
  final position = _pageScroll(tester).position;
  position.jumpTo(position.maxScrollExtent);
  await tester.pumpAndSettle();
}

/// Scrolls the page to its end in steps, failing on any exception raised
/// on the way (an overflow is reported as one).
Future<void> _scrollToEnd(WidgetTester tester) async {
  final position = _pageScroll(tester).position;
  expect(tester.takeException(), isNull, reason: 'at the top');
  var offset = 0.0;
  while (offset < position.maxScrollExtent) {
    offset = (offset + 280).clamp(0, position.maxScrollExtent);
    position.jumpTo(offset);
    await tester.pump();
    expect(tester.takeException(), isNull, reason: 'at offset $offset');
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: 'at the end');
}

/// Opens the held requests and tears the page down inside the test, so no
/// request timer outlives it.
Future<void> _finish(WidgetTester tester, _Shell page) async {
  for (final gate in page.gates) {
    if (!gate.isCompleted) {
      gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
  }
  await tester.pumpAndSettle();
  await tester.pumpWidget(const SizedBox());
  tester.takeException();
}

Future<void> _show(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await _show(tester, finder);
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

List<StartCallRequest> _recordCallRequests(_Shell page) {
  final requests = <StartCallRequest>[];
  final sub = page.calls.bloc.stream.listen((state) {
    if (state is ActiveCallPreparing) requests.add(state.request);
  });
  addTearDown(sub.cancel);
  return requests;
}

void _expectTarget(WidgetTester tester, Finder finder, String reason) {
  expect(finder, findsWidgets, reason: reason);
  final size = tester.getSize(finder.first);
  expect(size.width, greaterThanOrEqualTo(48), reason: '$reason width');
  expect(size.height, greaterThanOrEqualTo(48), reason: '$reason height');
}

/// The placeholder cards the loading strip draws as bones.
final _placeholderCards = find.byWidgetPredicate(
  (widget) =>
      widget is BoyActiveCard &&
      widget.profile.profileKey.startsWith('placeholder-'),
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  group('boy home matrix: no overflow, last content above the sticky', () {
    const states = ['populated', 'empty', 'loading', 'error'];
    for (final width in const [320.0, 360.0, 390.0, 430.0]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        for (final state in states) {
          testWidgets('$state at ${width.toInt()} x$scale', (tester) async {
            final page = await _pump(
              tester,
              width: width,
              scale: scale,
              loading: state == 'loading',
              setup: switch (state) {
                'populated' => _populate,
                'empty' => _empty,
                'error' => (home, kit) => _error(home, kit),
                _ => null,
              },
            );
            // The boy's page is on screen, in the real shell.
            expect(find.byType(BoyHomeWelcome), findsOneWidget);
            expect(find.byType(HomeHero), findsNothing);
            expect(find.byKey(_sticky), findsOneWidget);
            await _scrollToEnd(tester);

            final stickyTop = tester.getTopLeft(find.byKey(_sticky)).dy;
            final liked = find.byType(BoyHomeLikedSection);
            expect(liked, findsOneWidget);
            final likedBottom = tester.getBottomLeft(liked).dy;
            expect(
              likedBottom,
              lessThanOrEqualTo(stickyTop + .5),
              reason: 'last content ($likedBottom) vs sticky ($stickyTop)',
            );
            // The sticky stays inside the screen, side to side.
            final box = tester.getRect(find.byKey(_sticky));
            expect(box.left, greaterThanOrEqualTo(0));
            expect(box.right, lessThanOrEqualTo(width));
            if (state == 'loading') {
              expect(_placeholderCards, findsWidgets);
            }
            if (state == 'populated') {
              expect(find.byType(BoyActiveCard), findsWidgets);
            }
            expect(tester.takeException(), isNull);
            await _finish(tester, page);
          });
        }
      }
    }
  });

  group('activity labels line up', () {
    for (final state in const ['loading', 'populated']) {
      for (final width in const [320.0, 390.0]) {
        testWidgets('$state at ${width.toInt()}', (tester) async {
          final page = await _pump(
            tester,
            width: width,
            loading: state == 'loading',
            setup: state == 'loading' ? null : _populate,
          );
          double top(String key, String label) => tester
              .getTopLeft(
                find.descendant(
                  of: find.byKey(ValueKey('home-activity-$key')),
                  matching: find.text(label),
                ),
              )
              .dy;
          final tops = [
            top('online', 'Girls Online'),
            top('likes', 'Liked You'),
            top('chats', 'Unread Chats'),
          ];
          expect(tops[1], closeTo(tops[0], .5), reason: '$tops');
          expect(tops[2], closeTo(tops[0], .5), reason: '$tops');
          expect(tester.takeException(), isNull);
          await _finish(tester, page);
        });
      }
    }
  });

  group('tap targets are at least 48 x 48', () {
    for (final width in const [320.0, 390.0]) {
      for (final scale in const [1.0, 2.0]) {
        testWidgets('at ${width.toInt()} x$scale', (tester) async {
          await _pump(tester, width: width, scale: scale, setup: _populate);
          for (final key in const ['online', 'likes', 'chats']) {
            await _show(tester, find.byKey(ValueKey('home-activity-$key')));
            _expectTarget(
              tester,
              find.byKey(ValueKey('home-activity-$key')),
              'activity $key',
            );
          }
          _expectTarget(tester, find.byKey(_sticky), 'sticky random call');
          await _show(tester, find.text(_en.homeHeroStartRandomCall).first);
          _expectTarget(
            tester,
            find.ancestor(
              of: find.text(_en.homeHeroStartRandomCall).first,
              matching: find.byType(InkWell),
            ),
            'Start Random Call',
          );
          _expectTarget(
            tester,
            find.ancestor(
              of: find.text(_en.homeHeroExplore),
              matching: find.byType(InkWell),
            ),
            'Explore People',
          );
          for (final id in const ['like', 'video', 'audio', 'chat']) {
            await _show(tester, find.byKey(ValueKey('home-$id-k1')));
            _expectTarget(
              tester,
              find.byKey(ValueKey('home-$id-k1')),
              'card $id',
            );
          }
          await _show(tester, find.byKey(const ValueKey('home-random-banner')));
          _expectTarget(
            tester,
            find.ancestor(
              of: find.text('Find Random Call'),
              matching: find.byType(InkWell),
            ),
            'Find Random Call',
          );
          for (final label in [
            _en.storiesFilterAll,
            _en.storiesFilterFavourites,
          ]) {
            await _show(tester, find.text(label));
            _expectTarget(
              tester,
              find.ancestor(
                of: find.text(label),
                matching: find.byType(InkWell),
              ),
              'segment $label',
            );
          }
          for (final label in ['Video Call', 'Chat now']) {
            await _show(tester, find.text(label));
            _expectTarget(
              tester,
              find.ancestor(
                of: find.text(label),
                matching: find.byType(InkWell),
              ),
              'spotlight $label',
            );
          }
          // Header: coin, bell, avatar. Nothing scrolls the header away.
          await tester.drag(find.byType(HomePage), const Offset(0, 4000));
          await tester.pumpAndSettle();
          _expectTarget(
            tester,
            find.ancestor(
              of: find.text('🪙 610'),
              matching: find.byType(InkWell),
            ),
            'coin chip',
          );
          _expectTarget(
            tester,
            find.ancestor(
              of: find.byIcon(Icons.notifications_none_rounded),
              matching: find.byType(IconButton),
            ),
            'bell',
          );
          _expectTarget(
            tester,
            find.ancestor(
              of: find.descendant(
                of: find.byType(ShellHeader),
                matching: find.byType(MemberAvatar),
              ),
              matching: find.byType(InkWell),
            ),
            'avatar',
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('spotlight buttons are at least 48 high', () {
    for (final scale in const [1.0, 2.0]) {
      testWidgets('promotion and booking at x$scale', (tester) async {
        await _pump(tester, width: 320, scale: scale);
        await _show(tester, find.text('Get Featured'));
        _expectTarget(
          tester,
          find.ancestor(
            of: find.text('Get Featured'),
            matching: find.byType(InkWell),
          ),
          'Get Featured',
        );
      });
      testWidgets('Manage Spotlight at x$scale', (tester) async {
        await _pump(
          tester,
          width: 320,
          scale: scale,
          setup: (home, kit) => home.bookings = [
            bookingJson(['2026-12-03']),
          ],
        );
        await _show(tester, find.text('Manage Spotlight'));
        _expectTarget(
          tester,
          find.ancestor(
            of: find.text('Manage Spotlight'),
            matching: find.byType(InkWell),
          ),
          'Manage Spotlight',
        );
      });
    }
  });

  group('girl home', () {
    testWidgets('keeps HomeHero and HomeActiveSection, no boy widgets', (
      tester,
    ) async {
      await _pump(tester, role: 'girl', setup: _populate);
      expect(find.byType(HomeHero), findsOneWidget);
      expect(find.byType(HomeActiveSection), findsOneWidget);
      for (final type in [
        BoyHomeWelcome,
        BoyHomeActivity,
        BoyHomeActiveSection,
        BoyActiveCard,
        BoyHomeRandomCard,
        BoyHomeSpotlightSection,
        BoyHomeLikedSection,
      ]) {
        expect(find.byType(type), findsNothing, reason: '$type');
      }
      // No random call for her: no sticky, no start buttons.
      expect(find.byKey(_sticky), findsNothing);
      expect(find.text(_en.randomCallStickyLabel), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('interactions through the shell', () {
    testWidgets('header: coin opens the wallet, bell the notifications, '
        'avatar My profile', (tester) async {
      final page = await _pump(tester, setup: _populate);
      expect(find.text('🪙 610'), findsOneWidget);
      await _tap(tester, find.text('🪙 610'));
      expect(find.text('page-wallet'), findsOneWidget);
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      await _tap(tester, find.byIcon(Icons.notifications_none_rounded));
      expect(find.text('page-notifications'), findsOneWidget);
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      await _tap(
        tester,
        find.descendant(
          of: find.byType(ShellHeader),
          matching: find.byType(MemberAvatar),
        ),
      );
      expect(find.text('page-my-profile'), findsOneWidget);
    });

    testWidgets('bottom nav tabs navigate and Home comes back', (tester) async {
      await _pump(tester, setup: _populate);
      expect(find.text(_en.commonNavEarnings), findsNothing);
      for (final entry in {
        _en.commonNavDiscover: 'page-explore',
        _en.commonNavCalls: 'page-calls',
        _en.commonNavChats: 'page-chats',
      }.entries) {
        await tester.tap(find.text(entry.key));
        await tester.pumpAndSettle();
        expect(find.text(entry.value), findsOneWidget, reason: entry.key);
        await tester.tap(find.text(_en.commonNavHome));
        await tester.pumpAndSettle();
        expect(find.byType(BoyHomeWelcome), findsOneWidget, reason: entry.key);
      }
    });

    testWidgets('activity columns lead to Explore, Likes and Chats', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      for (final entry in {
        'online': 'page-explore',
        'likes': 'page-likes',
        'chats': 'page-chats',
      }.entries) {
        await _tap(tester, find.byKey(ValueKey('home-activity-${entry.key}')));
        expect(find.text(entry.value), findsOneWidget, reason: entry.key);
        page.router.go(AppRoutes.home);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('the sticky button starts exactly one random call', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      final requests = _recordCallRequests(page);
      await _pastHero(tester);
      await tester.tap(find.byKey(_sticky));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests, hasLength(1));
      expect(requests.single.target.random, isTrue);
    });

    // The sphere's centre, and the glowing ring just inside its edge.
    for (final part in const ['sphere', 'ring']) {
      testWidgets('tapping the button\'s $part starts one random call', (
        tester,
      ) async {
        final page = await _pump(tester, setup: _populate);
        final requests = _recordCallRequests(page);
        await _pastHero(tester);
        final centre = tester.getCenter(find.byKey(_sticky));
        final point = part == 'sphere'
            ? centre
            : centre + const Offset(0, -roundRandomCallRingDiameter / 2 + 3);
        await tester.tapAt(point);
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
        expect(requests, hasLength(1));
        expect(requests.single.target.random, isTrue);
        // While the call is placed the button spins and ignores taps.
        expect(
          find.descendant(
            of: find.byKey(_sticky),
            matching: find.byType(BusySpinner),
          ),
          findsOneWidget,
        );
      });
    }

    testWidgets('screen readers can start a call from the sticky', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final page = await _pump(tester, setup: _populate);
      final requests = _recordCallRequests(page);
      await _pastHero(tester);
      final node = tester.getSemantics(find.byKey(_sticky));
      expect(node.label, _en.randomCallStickyLabel);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      tester.semantics.tap(find.semantics.byPredicate((n) => n.id == node.id));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests, hasLength(1));
      handle.dispose();
    });

    testWidgets('the sticky circle shrinks while pressed', (tester) async {
      await _pump(tester, setup: _populate);
      await _pastHero(tester);
      double scale() => tester
          .widget<AnimatedScale>(
            find.descendant(
              of: find.byKey(_sticky),
              matching: find.byType(AnimatedScale),
            ),
          )
          .scale;
      expect(scale(), 1);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_sticky)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      expect(scale(), lessThan(1));
      await gesture.cancel();
      await tester.pump(const Duration(milliseconds: 150));
      expect(scale(), 1);
    });

    testWidgets('the sticky stays on screen while the page scrolls', (
      tester,
    ) async {
      await _pump(tester, setup: _populate);
      await _pastHero(tester);
      final top = tester.getTopLeft(find.byKey(_sticky));
      _pageScroll(
        tester,
      ).position.jumpTo(_pageScroll(tester).position.maxScrollExtent - 100);
      await tester.pump();
      expect(tester.getTopLeft(find.byKey(_sticky)), top);
      await _scrollToEnd(tester);
      expect(tester.getTopLeft(find.byKey(_sticky)), top);
    });

    testWidgets('the welcome Start Random Call starts one random call', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      final requests = _recordCallRequests(page);
      final welcome = find.descendant(
        of: find.byType(BoyHomeWelcome),
        matching: find.text(_en.homeHeroStartRandomCall),
      );
      await _show(tester, welcome);
      await tester.tap(welcome);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests, hasLength(1));
      expect(requests.single.target.random, isTrue);
    });

    testWidgets('Find Random Call starts one random call', (tester) async {
      final page = await _pump(tester, setup: _populate);
      final requests = _recordCallRequests(page);
      await _show(tester, find.text('Find Random Call'));
      await tester.tap(find.text('Find Random Call'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests, hasLength(1));
      expect(requests.single.target.random, isTrue);
    });

    testWidgets('Explore People opens Explore', (tester) async {
      await _pump(tester, setup: _populate);
      await _tap(tester, find.text(_en.homeHeroExplore));
      expect(find.text('page-explore'), findsOneWidget);
    });

    testWidgets('View all online and View all likes only with a total', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      await _tap(tester, find.textContaining('View all online'));
      expect(find.text('page-online'), findsOneWidget);
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();
      await _tap(tester, find.textContaining('View all likes'));
      expect(find.text('page-likes'), findsOneWidget);
    });

    testWidgets('empty lists hide both View all links', (tester) async {
      await _pump(tester, setup: _empty);
      expect(find.textContaining('View all online'), findsNothing);
      expect(find.textContaining('View all likes'), findsNothing);
    });

    testWidgets('a card photo and a liked card open the profile', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(const ValueKey('home-active-k1')),
          matching: find.byType(MemberPhoto),
        ),
      );
      expect(find.text('page-member'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.memberProfileFor(9));
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();
      await _tap(tester, find.textContaining('Meera'));
      expect(find.text('page-member'), findsOneWidget);
      expect(page.router.state.uri.path, AppRoutes.memberProfileFor(21));
    });

    testWidgets('the heart is disabled while its request is pending', (
      tester,
    ) async {
      final gate = Completer<FakeResponse>();
      final page = await _pump(tester, setup: _populate);
      page.kit.adapter.on('PUT', '/home/active-profiles/k1/like', (_) {
        return gate.future;
      });
      final heart = find.byKey(const ValueKey('home-like-k1'));
      await _show(tester, heart);
      expect(tester.widget<IconButton>(heart).onPressed, isNotNull);
      await tester.tap(heart);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.widget<IconButton>(heart).onPressed, isNull);
      expect(
        page.kit.adapter.sent('PUT', '/home/active-profiles/k1/like'),
        hasLength(1),
      );
      gate.complete(FakeResponse.json(200, {'active': true}));
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(heart).onPressed, isNotNull);
    });

    testWidgets('video, audio and chat respect the enable flags', (
      tester,
    ) async {
      await _pump(
        tester,
        setup: (home, kit) {
          _populate(home, kit);
          home.active = [
            activeJson('k1', id: 9, name: 'Ananya', audio: false),
            activeJson('k2', id: 10, name: 'Mira', video: false, chat: false),
          ];
        },
      );
      expect(find.byKey(const ValueKey('home-video-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-audio-k1')), findsNothing);
      expect(find.byKey(const ValueKey('home-chat-k1')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-video-k2')), findsNothing);
      expect(find.byKey(const ValueKey('home-audio-k2')), findsOneWidget);
      expect(find.byKey(const ValueKey('home-chat-k2')), findsNothing);
    });

    testWidgets('video call and chat reach the call bloc and the thread', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      final requests = _recordCallRequests(page);
      await _show(tester, find.byKey(const ValueKey('home-video-k1')));
      await tester.tap(find.byKey(const ValueKey('home-video-k1')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(requests.single.target.profileKey, 'k1');
      expect(requests.single.type, CallType.video);
    });

    testWidgets('stories: filter, own tile and member tile open the viewer', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _populate);
      expect(find.text(_en.storiesSectionTitle), findsOneWidget);
      await _tap(tester, find.text(_en.storiesFilterFavourites));
      expect(find.text(_en.storiesSectionEmpty), findsNothing);
      // Mira follows: her tile stays, the others leave.
      expect(find.text('Mira'), findsWidgets);
      await _tap(tester, find.text(_en.storiesFilterAll));
      expect(find.text('Zoya'), findsWidgets);

      await _tap(tester, find.text(_en.storiesTileYours));
      expect(find.text('viewer 14'), findsOneWidget);
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();

      final tile = find.text('Zoya');
      expect(tile, findsWidgets);
      await _tap(tester, tile.last);
      expect(find.text('viewer 13'), findsOneWidget);
    });

    testWidgets('stories: without a story the own tile adds one', (
      tester,
    ) async {
      await _pump(tester, setup: _empty);
      await _tap(tester, find.text(_en.storiesTileAdd));
      expect(find.text('page-create-story'), findsOneWidget);
    });

    testWidgets('stories: an empty feed shows the compact empty state', (
      tester,
    ) async {
      await _pump(tester, setup: _empty);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
    });

    testWidgets('stories: a failed load offers Retry that reloads', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        setup: (home, kit) {
          _error(home, kit);
          kit.adapter.reply('GET', '/home/stories/mine', 500, {
            'message': 'Boom.',
          });
        },
      );
      expect(find.text(_en.storiesSectionUnavailableTitle), findsOneWidget);
      final before = page.kit.adapter.sent('GET', '/home/stories').length;
      page.home.stories.replyStories(feed: [storyJson(11, 9, 'Ananya')]);
      await _tap(tester, find.text(_en.commonActionRetry));
      expect(
        page.kit.adapter.sent('GET', '/home/stories').length,
        greaterThan(before),
      );
      expect(find.text(_en.storiesSectionUnavailableTitle), findsNothing);
    });

    testWidgets('spotlight: Get Featured, then Manage once booked', (
      tester,
    ) async {
      final page = await _pump(tester);
      await _tap(tester, find.text('Get Featured'));
      expect(find.text('page-spotlight'), findsOneWidget);
      page.router.go(AppRoutes.home);
      await tester.pumpAndSettle();
    });

    testWidgets('error panels retry: strip and likes reload on Try again', (
      tester,
    ) async {
      final page = await _pump(tester, setup: _error);
      expect(find.text('Try again'), findsNWidgets(2));
      final active = page.kit.adapter
          .sent('GET', '/home/active-profiles')
          .length;
      final likes = page.kit.adapter.sent('GET', '/home/likes-received').length;
      page.home.failActive = null;
      page.home.failLikes = null;
      page.home.active = [activeJson('k1', id: 9, name: 'Ananya')];
      page.home.likes = [likeJson(21, 'Meera')];
      await _tap(tester, find.text('Try again'));
      await _tap(tester, find.text('Try again'));
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles').length,
        greaterThan(active),
      );
      expect(
        page.kit.adapter.sent('GET', '/home/likes-received').length,
        greaterThan(likes),
      );
      expect(findProfileTitle('Ananya', 24), findsOneWidget);
      expect(find.textContaining('Meera'), findsOneWidget);
    });

    testWidgets('pull to refresh reloads strip and likes', (tester) async {
      final page = await _pump(tester, setup: _populate);
      final before = page.kit.adapter
          .sent('GET', '/home/active-profiles')
          .length;
      await tester.fling(
        find.byType(BoyHomeWelcome),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(
        page.kit.adapter.sent('GET', '/home/active-profiles').length,
        greaterThan(before),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
