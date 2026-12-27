// Owner rule: Back navigation must never unintentionally disconnect an active
// call. Covers the app-level Back handler together with the call host.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_back_handler.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../../fakes/calls/call_harness.dart';
import '../../../fakes/calls/call_widgets.dart';
import '../../../helpers/pump_app.dart';

class _Rig {
  _Rig(this.h, this.active, this.incoming, this.router, this.exits);

  final CallHarness h;
  final ScriptedActiveCallBloc active;
  final ScriptedIncomingCallBloc incoming;
  final GoRouter router;
  final List<int> exits;

  String get location => router.routerDelegate.currentConfiguration.uri.path;
}

/// Home under the real [AppBackHandler] and [IncomingCallHost], plus the real
/// live call page at [AppRoutes.liveCall].
Future<_Rig> _pump(
  WidgetTester tester, {
  required ActiveCallState call,
  String initial = AppRoutes.home,
  bool canMinimize = true,
}) async {
  final h = CallHarness(role: 'girl');
  h.pip.statusValue = CallPipStatus(
    available: canMinimize,
    pipSupported: canMinimize,
    inPip: false,
  );
  h.pipBloc.add(const CallPipStarted());
  final active = ScriptedActiveCallBloc(h, call);
  final incoming = ScriptedIncomingCallBloc(h);
  final summary = callSummaryBlocFor(h.repository);
  final navigatorKey = GlobalKey<NavigatorState>();
  final blockers = AppBackBlockers();
  final exits = <int>[];
  final router = GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: initial,
    routes: [
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const Scaffold(body: Text('home')),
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
  addTearDown(() {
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
            exitApp: () async => exits.add(1),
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
  return _Rig(h, active, incoming, router, exits);
}

Future<void> _back(WidgetTester tester, {bool settle = true}) async {
  await tester.binding.handlePopRoute();
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(tick);
    await tester.pump(tick);
  }
}

void main() {
  testWidgets('Back on Home during a call keeps the call: no reopen, no exit', (
    tester,
  ) async {
    final rig = await _pump(tester, call: scriptedState());
    expect(find.text('home'), findsOneWidget);
    expect(find.byKey(const ValueKey('call-dock-window')), findsOneWidget);

    await _back(tester);
    expect(
      find.text('Your call is still on. Tap the call window to return.'),
      findsOneWidget,
    );
    expect(find.byType(LiveCallPage), findsNothing);
    expect(find.text('home'), findsOneWidget);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(rig.exits, isEmpty);
    expect(rig.active.hangUps, 0);
    expect(find.byKey(const ValueKey('call-dock-window')), findsOneWidget);
  });

  testWidgets('Back on Home without a call still arms and exits', (
    tester,
  ) async {
    final rig = await _pump(tester, call: const ActiveCallIdle());
    await _back(tester);
    expect(find.text('Press back again to exit'), findsOneWidget);
    expect(rig.exits, isEmpty);
    await _back(tester);
    expect(rig.exits, hasLength(1));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Back while the call rings does nothing and sends no decline', (
    tester,
  ) async {
    final rig = await _pump(tester, call: const ActiveCallIdle());
    rig.incoming.ring(scriptedCall(direction: 'incoming'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Accept'), findsOneWidget);

    await _back(tester, settle: false);
    await _back(tester, settle: false);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Press back again to exit'), findsNothing);
    expect(rig.location, AppRoutes.home);
    expect(rig.exits, isEmpty);
    expect(rig.h.api.sent('POST', '/calls/5/reject'), isEmpty);
  });

  for (final canMinimize in [true, false]) {
    testWidgets(
      'Back on the live call page minimizes into the app, never hangs up '
      '(device PiP: $canMinimize)',
      (tester) async {
        final rig = await _pump(
          tester,
          call: scriptedState(),
          canMinimize: canMinimize,
        );
        // The window waits while the full screen shows.
        rig.router.push(AppRoutes.liveCall).ignore();
        await tester.pumpAndSettle();
        expect(find.byType(LiveCallPage), findsOneWidget);
        expect(find.byKey(const ValueKey('call-dock-window')), findsNothing);

        await _back(tester);
        expect(find.text('End this call?'), findsNothing);
        expect(find.byType(LiveCallPage), findsNothing);
        expect(rig.location, AppRoutes.home);
        expect(find.byKey(const ValueKey('call-dock-window')), findsOneWidget);
        expect(rig.active.hangUps, 0);
        expect(rig.h.pip.minimizes, 0);
        expect(rig.exits, isEmpty);
      },
    );
  }
}
