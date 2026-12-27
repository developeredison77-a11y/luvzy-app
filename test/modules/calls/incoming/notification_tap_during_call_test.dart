// Owner rule: navigation must never unintentionally disconnect an active
// call. A notification tap while a call is live goes through the real
// router: it must push on top of the live call page, never replace it.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_back_handler.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/push/notification_tap_source.dart';
import 'package:luvzy_app/core/push/notification_taps.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../../fakes/calls/call_harness.dart';
import '../../../fakes/calls/call_widgets.dart';
import '../../../helpers/pump_app.dart';

class _Source implements NotificationTapSource {
  @override
  Future<NotificationTapEvent?> initialTap() async => null;

  @override
  Stream<NotificationTapEvent> get events => const Stream.empty();
}

NotificationTapEvent _tap(String link) =>
    NotificationTapEvent(foreground: false, link: link, notificationId: 7);

class _Rig {
  _Rig(this.h, this.active, this.router, this.taps);

  final CallHarness h;
  final ScriptedActiveCallBloc active;
  final GoRouter router;
  final NotificationTaps taps;

  String get location => router.routerDelegate.currentConfiguration.uri.path;
}

Future<_Rig> _pump(WidgetTester tester) async {
  final h = CallHarness(role: 'girl');
  h.pip.statusValue = CallPipStatus(
    available: true,
    pipSupported: true,
    inPip: false,
  );
  h.pipBloc.add(const CallPipStarted());
  final active = ScriptedActiveCallBloc(h, scriptedState());
  final incoming = ScriptedIncomingCallBloc(h);
  final summary = callSummaryBlocFor(h.repository);
  final navigatorKey = GlobalKey<NavigatorState>();
  final blockers = AppBackBlockers();
  final router = GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: AppRoutes.home,
    routes: [
      ShellRoute(
        builder: (context, state, child) => Scaffold(body: child),
        routes: [
          GoRoute(
            path: AppRoutes.home,
            builder: (context, state) => const Text('home'),
          ),
          GoRoute(
            path: AppRoutes.calls,
            builder: (context, state) => const Text('calls'),
          ),
          GoRoute(
            path: AppRoutes.chats,
            builder: (context, state) => const Text('chats'),
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.wallet,
        builder: (context, state) => const Scaffold(body: Text('wallet')),
      ),
      GoRoute(
        path: '/chats/:id',
        builder: (context, state) => const Scaffold(body: Text('chat')),
      ),
      GoRoute(
        path: AppRoutes.liveCall,
        builder: (context, state) => BlocProvider<CallSummaryBloc>.value(
          value: summary,
          child: const LiveCallPage(),
        ),
      ),
    ],
  );
  // Same wiring as injection_container: a call in progress turns go into push.
  final taps = NotificationTaps(
    source: _Source(),
    go: router.go,
    push: (path) => router.push<void>(path).ignore(),
    isSignedIn: () => true,
    isCallActive: () => active.state.isActive,
  );
  addTearDown(() async {
    await taps.dispose();
    router.dispose();
    active.close();
    incoming.close();
    summary.close();
    h.dispose();
  });
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ActiveCallBloc>.value(value: active),
          BlocProvider<IncomingCallBloc>.value(value: incoming),
          BlocProvider<CallPipBloc>.value(value: h.pipBloc),
          BlocProvider<CallDockBloc>.value(value: h.dockBloc),
          BlocProvider<AppStatusBloc>.value(value: h.statusBloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
          builder: (context, child) => AppBackHandler(
            router: router,
            navigatorKey: navigatorKey,
            blockers: blockers,
            exitApp: () async {},
            child: IncomingCallHost(
              router: router,
              navigatorKey: navigatorKey,
              backBlockers: blockers,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  router.push<void>(AppRoutes.liveCall).ignore();
  await tester.pumpAndSettle();
  return _Rig(h, active, router, taps);
}

void main() {
  testWidgets('a chat tap during a call pushes over the live call, no hang '
      'up, and Back returns to the call', (tester) async {
    final rig = await _pump(tester);
    expect(find.byType(LiveCallPage), findsOneWidget);

    rig.taps.open(_tap('/chats/12'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('chat'), findsOneWidget);
    expect(rig.active.hangUps, 0);
    // The call page is still in the stack, beneath the chat.
    expect(find.byType(LiveCallPage, skipOffstage: false), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LiveCallPage), findsOneWidget);
    expect(find.text('chat'), findsNothing);
    expect(rig.active.hangUps, 0);
  });

  testWidgets('a top-level tap (wallet) during a call also keeps the call', (
    tester,
  ) async {
    final rig = await _pump(tester);
    rig.taps.open(_tap('/wallet'));
    await tester.pumpAndSettle();
    expect(find.text('wallet'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.byType(LiveCallPage, skipOffstage: false), findsOneWidget);
    expect(rig.active.hangUps, 0);
  });

  testWidgets(
    'a shell tap (home, calls, chats) during a call does not navigate '
    'and the call page survives',
    (tester) async {
      final rig = await _pump(tester);
      for (final link in ['/home', '/calls', '/chats']) {
        rig.taps.open(_tap(link));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: link);
        expect(find.byType(LiveCallPage), findsOneWidget, reason: link);
        expect(find.text(link.substring(1)), findsNothing, reason: link);
      }
      expect(rig.active.hangUps, 0);
    },
  );

  testWidgets('control: without the call guard a go drops the live call page', (
    tester,
  ) async {
    final rig = await _pump(tester);
    rig.router.go(AppRoutes.wallet);
    await tester.pumpAndSettle();
    expect(find.byType(LiveCallPage, skipOffstage: false), findsNothing);
  });
}
