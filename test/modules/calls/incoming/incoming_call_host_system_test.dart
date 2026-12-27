// The ring host answers a call chosen in the system notification through
// the same accept path as the Accept button.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/lifecycle/call_block.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/incoming_call_system_action.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../../fakes/calls/call_fakes.dart';
import '../../../fakes/calls/call_harness.dart';
import '../../../helpers/pump_app.dart';

Future<CallHarness> _pumpHost(
  WidgetTester tester,
  GatedHttpAdapter api, {
  CallBlock? callBlock,
}) async {
  final h = CallHarness(adapter: api, role: 'girl');
  final navigatorKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: navigatorKey,
    routes: [
      GoRoute(path: '/', builder: (context, state) => const Text('home')),
      GoRoute(
        path: AppRoutes.liveCall,
        builder: (context, state) => const Text('live'),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<IncomingCallBloc>.value(value: h.incoming),
          BlocProvider<CallDockBloc>.value(value: h.dockBloc),
          BlocProvider<AppStatusBloc>.value(value: h.statusBloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
          builder: (context, child) => IncomingCallHost(
            router: router,
            navigatorKey: navigatorKey,
            callBlock: callBlock,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return h;
}

void main() {
  testWidgets('Answering runs the existing accept path, no ring screen', (
    tester,
  ) async {
    final api = GatedHttpAdapter()
      ..reply('GET', '/calls/incoming', 200, {'data': null})
      ..reply('GET', '/calls/5', 200, callBody(callJson(direction: 'incoming')))
      ..reply(
        'POST',
        '/calls/5/accept',
        200,
        sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
    final h = await _pumpHost(tester, api);
    h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
    await tester.pump(tick);

    h.systemUi.raise(IncomingCallSystemActionKind.answer, 5);
    await tester.pump(tick);
    await tester.pump(tick);
    await tester.pump(tick);

    expect(api.sent('POST', '/calls/5/accept'), hasLength(1));
    expect(h.systemUi.dismissed, contains(5));
    expect(find.text('Accept'), findsNothing);
    await h.close(tester);
  });

  testWidgets('Answering while calls are blocked rejects, never accepts', (
    tester,
  ) async {
    final api = GatedHttpAdapter()
      ..reply('GET', '/calls/incoming', 200, {'data': null})
      ..reply('GET', '/calls/5', 200, callBody(callJson(direction: 'incoming')))
      ..reply('POST', '/calls/5/reject', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/accept',
        200,
        sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
      );
    final block = CallBlock()..set(true);
    final h = await _pumpHost(tester, api, callBlock: block);
    h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
    await tester.pump(tick);

    h.systemUi.raise(IncomingCallSystemActionKind.answer, 5);
    await tester.pump(tick);
    await tester.pump(tick);
    await tester.pump(tick);
    await tester.pump(tick);

    expect(api.sent('POST', '/calls/5/accept'), isEmpty);
    expect(api.sent('POST', '/calls/5/reject'), hasLength(1));
    expect(h.systemUi.dismissed, contains(5));
    await h.close(tester);
  });

  testWidgets('Unavailable shows the calls-unavailable toast', (tester) async {
    final api = GatedHttpAdapter()
      ..reply('GET', '/calls/incoming', 200, {'data': null})
      ..reply(
        'GET',
        '/calls/5',
        200,
        callBody(callJson(direction: 'incoming', status: 'cancelled')),
      );
    final h = await _pumpHost(tester, api);
    h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
    await tester.pump(tick);

    h.systemUi.raise(IncomingCallSystemActionKind.answer, 5);
    await tester.pump(tick);
    await tester.pump(tick);
    await tester.pump(tick);

    expect(find.text(appText.callsUnavailableMessage), findsOneWidget);
    expect(api.sent('POST', '/calls/5/accept'), isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await h.close(tester);
  });

  group('app lifecycle', () {
    Future<(CallHarness, GatedHttpAdapter)> pumpPolling(
      WidgetTester tester,
    ) async {
      final api = GatedHttpAdapter()
        ..reply('GET', '/calls/incoming', 200, {'data': null});
      final h = await _pumpHost(tester, api);
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      return (h, api);
    }

    testWidgets('inactive (notification shade) keeps polling', (tester) async {
      final (h, api) = await pumpPolling(tester);
      final before = api.sent('GET', '/calls/incoming').length;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump(const Duration(seconds: 7));

      expect(
        api.sent('GET', '/calls/incoming').length,
        greaterThan(before),
        reason: 'the ring must still reach a girl with the shade pulled down',
      );
      await h.close(tester);
    });

    testWidgets('hidden and paused stop polling, resumed starts it again', (
      tester,
    ) async {
      final (h, api) = await pumpPolling(tester);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(tick);
      final hidden = api.sent('GET', '/calls/incoming').length;
      await tester.pump(const Duration(seconds: 7));
      expect(api.sent('GET', '/calls/incoming').length, hidden);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 7));
      expect(api.sent('GET', '/calls/incoming').length, hidden);

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(tick);
      await tester.pump(const Duration(seconds: 4));
      expect(api.sent('GET', '/calls/incoming').length, greaterThan(hidden));
      await h.close(tester);
    });
  });
}
