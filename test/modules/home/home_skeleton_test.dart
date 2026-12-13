// The Home skeleton against the loaded page: every section is as tall as the
// loaded section it stands for (boy and girl, three phone widths, three text
// scales), the page does not change its scroll extent when it is replaced,
// it is announced once and cannot be tapped, and it never overflows.
//
// "Skeleton" is the page while the member's profile loads (`/auth/me`
// held); "loaded" is the profile released with every section (and the
// stories) still loading.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_active_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_liked_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_random_card.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_skeleton.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_skeletons.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_spotlight_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_welcome.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/girl_home_skeleton.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_active_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_hero.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_liked_section.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_skeleton_hint.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_skeletons.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_spotlight_section.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_rail.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/app_fonts.dart';

const _height = 844.0;

class _Page {
  _Page(this.tester, this.router, this.calls, this.gates, this.me, this.role);

  final WidgetTester tester;
  final GoRouter router;
  final CallHarness calls;
  final List<Completer<FakeResponse>> gates;
  final Completer<FakeResponse> me;
  final String role;

  /// Lets the profile through: the page leaves its skeleton, every section
  /// still loading.
  Future<void> releaseProfile() async {
    me.complete(FakeResponse.json(200, accountJson(role: role)));
    await tester.pumpAndSettle();
  }

  /// Opens everything still held and tears the page down inside the test.
  Future<void> finish() async {
    for (final gate in gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    if (!me.isCompleted) {
      me.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    tester.takeException();
  }
}

/// Home on its own (no shell) with `/auth/me` and every section held.
Future<_Page> _pump(
  WidgetTester tester, {
  required String role,
  required double width,
  required double scale,
}) async {
  tester.view.physicalSize = Size(width * 2, _height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  final home = HomeKit(kit, role: role);
  final gates = <Completer<FakeResponse>>[];
  for (final path in const [
    '/home/active-profiles',
    '/home/likes-received',
    '/home/stories',
    '/spotlight/current',
    '/spotlight',
    '/chat/unread-count',
  ]) {
    final gate = Completer<FakeResponse>();
    gates.add(gate);
    kit.adapter.on('GET', path, (_) => gate.future);
  }
  final me = Completer<FakeResponse>();
  kit.adapter.on('GET', '/auth/me', (_) => me.future);
  final calls = CallHarness(role: role);
  final homeBloc = home.homeBloc()..add(const HomeStarted());
  final railBloc = home.railBloc()..add(const StoriesRailStarted());
  addTearDown(() async {
    for (final gate in gates) {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
    }
    if (!me.isCompleted) {
      me.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    }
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
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => MultiBlocProvider(
          providers: [
            BlocProvider<HomeBloc>.value(value: homeBloc),
            BlocProvider<StoriesRailBloc>.value(value: railBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: Scaffold(
            body: HomePage(
              skeletonHint: HomeSkeletonHint(role: role, firstName: 'Asha'),
            ),
          ),
        ),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.likes, 'page-likes'),
      stubRoute(AppRoutes.chats, 'page-chats'),
      stubRoute(AppRoutes.online, 'page-online'),
      stubRoute(AppRoutes.spotlight, 'page-spotlight'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return _Page(tester, router, calls, gates, me, role);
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

/// Where each section sits: its top below the first section's top, and its
/// height. A section is a [Finder] or, for the stories, the span from the
/// eyebrow to the rail.
List<(double top, double height)> _layout(
  WidgetTester tester,
  List<Rect Function()> sections,
) {
  final rects = [for (final section in sections) section()];
  final origin = rects.first.top;
  return [for (final r in rects) (r.top - origin, r.height)];
}

Rect Function() _rect(WidgetTester tester, Finder finder) =>
    () => tester.getRect(finder);

/// The stories block as the loaded page lays it out: eyebrow to the end of
/// the rail.
Rect Function() _stories(WidgetTester tester) => () {
  final eyebrow = tester.getRect(find.text(appText.homeStoriesEyebrow));
  final rail = tester.getRect(find.byType(StoriesRail));
  return Rect.fromLTRB(eyebrow.left, eyebrow.top, rail.right, rail.bottom);
};

void _expectSameLayout(
  List<(double, double)> skeleton,
  List<(double, double)> loaded,
  List<String> names,
  String reason,
) {
  expect(skeleton.length, loaded.length);
  for (var i = 0; i < names.length; i++) {
    expect(
      skeleton[i].$1,
      closeTo(loaded[i].$1, .5),
      reason: '$reason: ${names[i]} top',
    );
    expect(
      skeleton[i].$2,
      closeTo(loaded[i].$2, .5),
      reason: '$reason: ${names[i]} height',
    );
  }
}

/// Every semantics node of the page.
List<SemanticsNode> _semantics(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  var root = tester.getSemantics(find.byType(HomePage));
  while (root.parent != null) {
    root = root.parent!;
  }
  visit(root);
  return nodes;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  for (final role in const ['boy', 'girl']) {
    for (final width in const [320.0, 390.0, 430.0]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        testWidgets(
          '$role skeleton matches the loaded page at ${width.toInt()} x $scale',
          (tester) async {
            final page = await _pump(
              tester,
              role: role,
              width: width,
              scale: scale,
            );
            final boy = role == 'boy';
            final reason = '$role ${width.toInt()} x $scale';

            // The skeleton.
            expect(
              find.byType(boy ? BoyHomeSkeleton : GirlHomeSkeleton),
              findsOneWidget,
            );
            final names = boy
                ? const [
                    'welcome',
                    'activity',
                    'active',
                    'random card',
                    'stories',
                    'spotlight',
                    'liked',
                  ]
                : const ['hero', 'active', 'stories', 'spotlight', 'liked'];
            final skeleton = _layout(tester, [
              for (final type
                  in boy
                      ? [
                          BoyWelcomeSkeleton,
                          BoyActivitySkeleton,
                          BoyActiveSectionSkeleton,
                          BoyRandomCardSkeleton,
                          BoyStoriesSkeleton,
                          BoySpotlightSkeleton,
                          BoyLikedSkeleton,
                        ]
                      : [
                          GirlHeroSkeleton,
                          GirlActiveSectionSkeleton,
                          HomeStoriesSkeleton,
                          HomeSpotlightSkeleton,
                          GirlLikedSkeleton,
                        ])
                _rect(tester, find.byType(type)),
            ]);
            final skeletonExtent = _pageScroll(tester).position.maxScrollExtent;
            expect(tester.takeException(), isNull, reason: '$reason skeleton');

            // The loaded page, every section still loading.
            await page.releaseProfile();
            expect(
              find.byType(boy ? BoyHomeSkeleton : GirlHomeSkeleton),
              findsNothing,
            );
            final loaded = _layout(tester, [
              for (final finder
                  in boy
                      ? [
                          find.byType(BoyHomeWelcome),
                          find.byType(BoyHomeActivity),
                          find.byType(BoyHomeActiveSection),
                          find.byType(BoyHomeRandomCard),
                        ]
                      : [find.byType(HomeHero), find.byType(HomeActiveSection)])
                _rect(tester, finder),
              _stories(tester),
              for (final finder
                  in boy
                      ? [
                          find.byType(BoyHomeSpotlightSection),
                          find.byType(BoyHomeLikedSection),
                        ]
                      : [
                          find.byType(HomeSpotlightSection),
                          find.byType(HomeLikedSection),
                        ])
                _rect(tester, finder),
            ]);
            expect(tester.takeException(), isNull, reason: '$reason loaded');
            _expectSameLayout(skeleton, loaded, names, reason);
            expect(
              _pageScroll(tester).position.maxScrollExtent,
              closeTo(skeletonExtent, .5),
              reason: '$reason scroll extent',
            );
            await page.finish();
          },
        );
      }
    }
  }

  for (final role in const ['boy', 'girl']) {
    testWidgets('$role skeleton: one "Loading…" node and no buttons', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final page = await _pump(tester, role: role, width: 390, scale: 1);
      final nodes = _semantics(tester);
      final loading = nodes.where(
        (node) => node.label == appText.commonLoading,
      );
      expect(loading, hasLength(1));
      expect(
        nodes.where(
          (node) => node.getSemanticsData().hasFlag(SemanticsFlag.isButton),
        ),
        isEmpty,
        reason: 'no button while loading',
      );
      expect(
        nodes.where(
          (node) => node.getSemanticsData().hasFlag(SemanticsFlag.isFocusable),
        ),
        isEmpty,
        reason: 'nothing focusable while loading',
      );
      await page.finish();
      handle.dispose();
    });

    testWidgets('$role skeleton: tapping the placeholders does nothing', (
      tester,
    ) async {
      final page = await _pump(tester, role: role, width: 390, scale: 1);
      final started = <ActiveCallState>[];
      final sub = page.calls.bloc.stream.listen(started.add);
      addTearDown(sub.cancel);
      final scroll = _pageScroll(tester);
      final extent = scroll.position.maxScrollExtent;
      for (final offset in [0.0, extent / 3, 2 * extent / 3, extent]) {
        scroll.position.jumpTo(offset);
        await tester.pump();
        // A grid of taps over the whole viewport.
        for (var y = 90.0; y < _height - 100; y += 60) {
          for (var x = 30.0; x < 390; x += 90) {
            await tester.tapAt(Offset(x, y));
          }
        }
        await tester.pump();
      }
      expect(page.router.state.uri.path, AppRoutes.home);
      expect(started, isEmpty);
      expect(tester.takeException(), isNull);
      await page.finish();
    });
  }
}
