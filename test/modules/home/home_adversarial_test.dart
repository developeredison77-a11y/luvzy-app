// Adversarial Home checks: both random-call entries tapped in one frame send
// one request, and the active strip survives a very long verified name at
// the largest text scale on the narrowest phone.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/support/module_test_kit.dart';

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

void main() {
  testWidgets('banner and hero Start tapped in one frame send one request', (
    tester,
  ) async {
    final page = await _pump(tester);
    final requests = _recordCallRequests(page);
    final before = page.calls.api.sent('GET', '/calls/config').length;
    final banner = find.text('Random Video Calls');
    final hero = find.text('Start Random Call');
    await tester.ensureVisible(hero.first);
    await tester.pumpAndSettle();
    await tester.tap(hero.first);
    await tester.tap(banner.first, warnIfMissed: false);
    await tester.tap(hero.first);
    await tester.pump(tick);
    await tester.pump(tick);
    expect(requests, hasLength(1));
    expect(requests.single.target.random, isTrue);
    await tester.pump(const Duration(seconds: 25));
    expect(page.calls.api.sent('GET', '/calls/config'), hasLength(before + 1));
  });

  testWidgets('active strip: 40-char verified name, text x2, 320 wide', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(320, 640),
      textScale: 2,
      setup: (home) => home.active = [
        activeJson('k1', id: 9, name: 'Maximilian-Alexandrina Montgomery-Smi'),
        activeJson('k2', id: 10, name: 'A' * 40),
        activeJson('k3', id: 11, name: 'Zoe Quinn Park Lee', liked: true),
      ],
    );
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('home-active-k1')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-active-k2')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
