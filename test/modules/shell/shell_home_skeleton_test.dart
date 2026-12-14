// The shell around Home while the member's profile loads: the account's role
// (read from the auth gate) draws the right frame from the first frame, with
// bone placeholders for the balance pill or presence dot, the avatar and the
// sticky random-call button, and the real parts replace them in place. Other
// routes, and Home without a role, keep today's frame.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_event.dart';
import 'package:luvzy_app/modules/home/home/presentation/pages/home_page.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/boy/boy_home_skeleton.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/girl_home_skeleton.dart';
import 'package:luvzy_app/modules/home/home/presentation/widgets/home_skeleton_hint.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/widgets/shell_header.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/widgets/shell_nav_bar.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/calls/random/presentation/sticky_random_call_button.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/home/home_kit.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/app_fonts.dart';

final _en = appText;

const _real = ValueKey('sticky-random-call');
const _bones = ValueKey('sticky-random-call-placeholder');
const _balanceBones = ValueKey('shell-balance-placeholder');
const _presenceBones = ValueKey('shell-presence-placeholder');
const _avatarBones = ValueKey('shell-avatar-placeholder');

/// The glowing bar under the selected nav label: exactly one, on every frame
/// that has a selected tab.
final _indicator = find.byKey(const ValueKey('nav-selected-indicator'));

class _Frame {
  _Frame(this.tester, this.me, this.gates, this.role, this.insets, this.calls);

  final WidgetTester tester;
  final Completer<FakeResponse> me;
  final List<Completer<FakeResponse>> gates;
  final String role;

  /// The bottom padding the page below the header reads, per build.
  final List<double> insets;
  final CallHarness calls;

  double get inset => insets.last;

  Future<void> releaseProfile() async {
    me.complete(FakeResponse.json(200, accountJson(role: role)));
    await tester.pumpAndSettle();
  }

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

/// The shell with Home inside, `/auth/me` held until the test releases it.
/// [hint] is what the auth gate knows; null for an offline start.
Future<_Frame> _pump(
  WidgetTester tester, {
  required String role,
  String initial = AppRoutes.home,
  bool hint = true,
}) async {
  tester.view.physicalSize = const Size(390 * 2, 844 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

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
    // The girl's hero stays on its loading bar.
    '/chat/unread-count',
  ]) {
    final gate = Completer<FakeResponse>();
    gates.add(gate);
    kit.adapter.on('GET', path, (_) => gate.future);
  }
  final me = Completer<FakeResponse>();
  kit.adapter.on('GET', '/auth/me', (_) => me.future);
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
    if (!me.isCompleted) {
      me.complete(FakeResponse.json(500, {'message': 'Boom.'}));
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
  final insets = <double>[];
  await pumpRouted(
    tester,
    mediaAuth: home.mediaAuth,
    initial: initial,
    routes: [
      ShellRoute(
        builder: (context, state, child) => MultiBlocProvider(
          providers: [
            BlocProvider<ShellBloc>.value(value: shellBloc),
            BlocProvider<ActiveCallBloc>.value(value: calls.bloc),
          ],
          child: ShellPage(
            location: state.uri.path,
            roleHint: hint ? role : null,
            child: child,
          ),
        ),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => MultiBlocProvider(
              providers: [
                BlocProvider<HomeBloc>.value(value: homeBloc),
                BlocProvider<StoriesRailBloc>.value(value: railBloc),
              ],
              child: Builder(
                builder: (context) {
                  insets.add(MediaQuery.paddingOf(context).bottom);
                  return HomePage(
                    skeletonHint: hint
                        ? HomeSkeletonHint(role: role, firstName: 'Asha')
                        : null,
                  );
                },
              ),
            ),
          ),
          stubRoute(AppRoutes.explore, 'page-explore'),
          stubRoute(AppRoutes.wallet, 'page-wallet'),
        ],
      ),
    ],
  );
  return _Frame(tester, me, gates, role, insets, calls);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  testWidgets('boy, before the profile: the whole frame is drawn as bones', (
    tester,
  ) async {
    final frame = await _pump(tester, role: 'boy');
    expect(find.byType(BoyHomeSkeleton), findsOneWidget);
    expect(find.byKey(_balanceBones), findsOneWidget);
    expect(find.byKey(_avatarBones), findsOneWidget);
    expect(find.byType(MemberAvatar), findsNothing);
    expect(find.byKey(_bones), findsOneWidget);
    expect(find.byKey(_real), findsNothing);
    expect(_indicator, findsOneWidget);
    expect(find.byKey(_presenceBones), findsNothing);
    // The placeholder has the real button's size, so nothing moves later.
    final context = tester.element(find.byType(ShellNavBar));
    final tall = roundRandomCallHeight(context);
    expect(tester.getSize(find.byKey(_bones)).height, closeTo(tall, 1));
    expect(frame.inset, 12 + tall + 16);
    // The logo stays (real, not a bone).
    expect(find.byType(ShellHeader), findsOneWidget);
    expect(tester.takeException(), isNull);
    await frame.finish();
  });

  testWidgets('boy: the real parts replace the bones in place', (tester) async {
    final frame = await _pump(tester, role: 'boy');
    final navBefore = tester.getRect(find.byType(ShellNavBar));
    final bodyBefore = tester.getRect(find.byType(HomePage));
    final stickyBefore = tester.getRect(find.byKey(_bones));
    final insetBefore = frame.inset;
    final scroll = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(HomePage),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    final extentBefore = scroll.maxScrollExtent;

    await frame.releaseProfile();

    expect(find.byKey(_balanceBones), findsNothing);
    expect(find.byKey(_avatarBones), findsNothing);
    expect(find.byKey(_bones), findsNothing);
    expect(find.byKey(_real), findsOneWidget);
    expect(find.text('🪙 610'), findsOneWidget);
    expect(find.byType(MemberAvatar), findsOneWidget);
    expect(find.byType(BoyHomeSkeleton), findsNothing);
    expect(tester.getRect(find.byType(ShellNavBar)), navBefore);
    expect(tester.getRect(find.byType(HomePage)), bodyBefore);
    // The sticky hides while the hero button is on screen: scroll past it.
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    final stickyAfter = tester.getRect(find.byKey(_real));
    expect(stickyAfter.center.dx, closeTo(stickyBefore.center.dx, .5));
    expect(stickyAfter.bottom, closeTo(stickyBefore.bottom, 1));
    expect(frame.inset, insetBefore);
    expect(scroll.maxScrollExtent, closeTo(extentBefore, .5));
    expect(_indicator, findsOneWidget);
    expect(tester.takeException(), isNull);
    await frame.finish();
  });

  testWidgets('boy: the placeholders cannot be tapped', (tester) async {
    final frame = await _pump(tester, role: 'boy');
    final callState = frame.calls.bloc.state;
    await tester.tap(find.byKey(_bones), warnIfMissed: false);
    await tester.tap(find.byKey(_balanceBones), warnIfMissed: false);
    await tester.pump();
    expect(frame.calls.bloc.state, callState);
    expect(find.text('page-wallet'), findsNothing);
    expect(find.byType(HomePage), findsOneWidget);
    await frame.finish();
  });

  testWidgets('girl, before the profile: presence bone, Earnings, no sticky', (
    tester,
  ) async {
    final frame = await _pump(tester, role: 'girl');
    expect(find.byType(GirlHomeSkeleton), findsOneWidget);
    expect(find.byKey(_presenceBones), findsOneWidget);
    expect(find.byKey(_balanceBones), findsNothing);
    expect(find.byKey(_avatarBones), findsOneWidget);
    expect(find.byKey(_bones), findsNothing);
    expect(find.byKey(_real), findsNothing);
    expect(_indicator, findsOneWidget);
    expect(find.text(_en.commonNavEarnings), findsOneWidget);
    expect(frame.inset, 0);
    final nav = tester.getRect(find.byType(ShellNavBar));
    final insetBefore = frame.inset;

    await frame.releaseProfile();

    expect(find.byKey(_presenceBones), findsNothing);
    expect(find.byKey(_avatarBones), findsNothing);
    expect(find.byKey(_real), findsNothing);
    expect(find.byKey(_bones), findsNothing);
    expect(find.text(_en.commonNavEarnings), findsOneWidget);
    expect(tester.getRect(find.byType(ShellNavBar)), nav);
    expect(frame.inset, insetBefore);
    expect(tester.takeException(), isNull);
    await frame.finish();
  });

  testWidgets('another route in ShellInitial keeps today\'s frame', (
    tester,
  ) async {
    final frame = await _pump(tester, role: 'boy', initial: AppRoutes.explore);
    expect(find.text('page-explore'), findsOneWidget);
    expect(find.byKey(_balanceBones), findsNothing);
    expect(find.byKey(_presenceBones), findsNothing);
    expect(find.byKey(_avatarBones), findsNothing);
    expect(find.byKey(_bones), findsNothing);
    expect(find.byKey(_real), findsNothing);
    expect(_indicator, findsOneWidget);
    expect(find.byType(MemberAvatar), findsOneWidget);
    expect(find.text(_en.commonNavEarnings), findsNothing);
    await frame.finish();
  });

  testWidgets('without a role hint Home keeps the neutral frame and the boy '
      'skeleton', (tester) async {
    final frame = await _pump(tester, role: 'boy', hint: false);
    expect(find.byType(BoyHomeSkeleton), findsOneWidget);
    expect(find.byKey(_balanceBones), findsNothing);
    expect(find.byKey(_avatarBones), findsNothing);
    expect(find.byKey(_bones), findsNothing);
    expect(find.byKey(_real), findsNothing);
    expect(_indicator, findsOneWidget);
    expect(find.byType(MemberAvatar), findsOneWidget);
    expect(frame.inset, 0);
    await frame.finish();
  });
}
