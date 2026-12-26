// Port of test/call_history_test.dart (7 scenarios: repository hide and the
// call log's swipe-to-remove) plus new tests for the Calls page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_state.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/pages/calls_page.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_history_tile.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_peer_safety.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart'
    show CallType;
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/safety/block/presentation/widgets/block_member_sheet.dart';
import 'package:luvzy_app/modules/safety/domain/entities/blocked_member.dart';
import 'package:luvzy_app/modules/safety/safety_module.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/calls/call_alerts_fakes.dart';
import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

Map<String, Object?> _page(List<Map<String, Object?>> calls) => {
  'data': calls,
  'meta': {'current_page': 1, 'last_page': 1},
};

GatedHttpAdapter _api(List<Map<String, Object?>> Function() calls) =>
    GatedHttpAdapter()
      ..on('GET', '/calls', (_) => FakeResponse.json(200, _page(calls())));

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

Future<(CallHarness, CallsBloc)> _pumpCalls(
  WidgetTester tester,
  GatedHttpAdapter api, {
  String role = 'boy',
  CallReportSheet? reportSheet,
  CallBlockSheet? blockSheet,
}) async {
  final h = CallHarness(adapter: api, role: role);
  final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
  addTearDown(() {
    AppToast.dismiss();
    bloc.close();
    h.dispose();
  });
  await pumpApp(
    tester,
    CallsPage(
      reportSheet: reportSheet ?? SafetySheets.report,
      blockSheet: blockSheet ?? SafetySheets.block,
    ),
    providers: [
      BlocProvider<CallsBloc>.value(value: bloc),
      BlocProvider<ActiveCallBloc>.value(value: h.bloc),
      BlocProvider<CallAlertsBloc>.value(
        value: CallAlertsRig(h.repository).bloc,
      ),
    ],
  );
  await tester.pumpAndSettle();
  return (h, bloc);
}

/// [_pumpCalls] inside a router, for the random card: it opens the Random Call
/// page, so the route's visits are recorded in [visits].
Future<CallHarness> _pumpCallsRouted(
  WidgetTester tester,
  GatedHttpAdapter api,
  List<String?> visits,
) async {
  final h = CallHarness(adapter: api);
  final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
  final alerts = CallAlertsRig(h.repository);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const CallsPage()),
      GoRoute(
        path: AppRoutes.randomCall,
        builder: (context, state) {
          visits.add(state.uri.queryParameters['type']);
          return const Scaffold(body: Text('random page'));
        },
      ),
    ],
  );
  addTearDown(() {
    AppToast.dismiss();
    router.dispose();
    bloc.close();
    h.dispose();
  });
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<CallsBloc>.value(value: bloc),
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<CallAlertsBloc>.value(value: alerts.bloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return h;
}

/// An ended call that was answered (callJson leaves answered_at empty for
/// ended calls, which makes them missed).
Map<String, Object?> _answered(
  int id, {
  String direction = 'outgoing',
  int duration = 135,
  String name = 'Ananya',
}) =>
    callJson(id: id, status: 'ended', duration: duration, direction: direction)
      ..['answered_at'] = '2026-11-19T10:00:05+00:00'
      ..['peer'] = {'id': 100 + id, 'name': name, 'age': 24, 'role': 'girl'};

/// An ended call nobody picked up.
Map<String, Object?> _unanswered(int id, {String direction = 'outgoing'}) =>
    callJson(id: id, status: 'ended', direction: direction)
      ..['peer'] = {
        'id': 100 + id,
        'name': 'Peer$id',
        'age': 24,
        'role': 'girl',
      };

Finder _tab(CallKindFilter filter) =>
    find.byKey(ValueKey('calls-filter-${filter.name}'));

void main() {
  group('hiding a call (repository)', () {
    test('sends DELETE /calls/{id}', () async {
      final api = GatedHttpAdapter()
        ..reply('DELETE', '/calls/7', 200, {
          'data': {'id': 7, 'hidden': true},
        });
      final h = CallHarness(adapter: api);
      await h.repository.hide(7);
      expect(api.sent('DELETE', '/calls/7'), hasLength(1));
      await h.dispose();
    });

    test('surfaces the server message when the call is still live', () async {
      final api = GatedHttpAdapter()
        ..reply('DELETE', '/calls/7', 409, {
          'message': 'You can remove a call after it has ended.',
        });
      final h = CallHarness(adapter: api);
      await expectLater(
        h.repository.hide(7),
        throwsA(
          isA<Failure>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.serverMessage,
                'message',
                'You can remove a call after it has ended.',
              ),
        ),
      );
      await h.dispose();
    });

    test('reports a network failure', () async {
      final api = GatedHttpAdapter()
        ..on('DELETE', '/calls/7', (_) => throw const SocketException('down'));
      final h = CallHarness(adapter: api);
      await expectLater(
        h.repository.hide(7),
        throwsA(
          isA<Failure>().having((e) => e.kind, 'kind', FailureKind.network),
        ),
      );
      await h.dispose();
    });
  });

  group('call log swipe to delete', () {
    final ended = callJson(id: 11, status: 'ended', duration: 30)
      ..['peer'] = {'id': 9, 'name': 'Ananya', 'age': 24, 'role': 'girl'};
    final other = callJson(id: 12, status: 'ended', duration: 90)
      ..['peer'] = {'id': 10, 'name': 'Meera', 'age': 25, 'role': 'girl'};
    final live = callJson(id: 13, status: 'ongoing')
      ..['peer'] = {'id': 14, 'name': 'Kavya', 'age': 27, 'role': 'girl'};

    /// The row is found by its Dismissible key (the call id): the peer name
    /// is no longer shown in the row.
    Finder row(int id) => find.byKey(ValueKey(id));

    Future<void> swipe(WidgetTester tester, int id) async {
      await tester.drag(row(id), const Offset(-700, 0));
      await tester.pumpAndSettle();
      // The requests behind the swipe finish on fake-time ticks.
      for (var i = 0; i < 10; i++) {
        await tester.pump(tick);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('hides the call on the server and keeps it gone', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      var hidden = false;
      final api = _api(() => [if (!hidden) ended, other])
        ..on('DELETE', '/calls/11', (_) {
          hidden = true;
          return FakeResponse.json(200, {
            'data': {'id': 11, 'hidden': true},
          });
        });
      await _pumpCalls(tester, api);
      expect(row(11), findsOneWidget);

      await swipe(tester, 11);

      expect(api.sent('DELETE', '/calls/11'), hasLength(1));
      expect(row(11), findsNothing);
      expect(row(12), findsOneWidget);
      // Hiding removes the row locally: no reload of the history.
      expect(api.sent('GET', '/calls'), hasLength(1));
      // Confirmed by the server: the member sees it.
      expect(find.text('Call removed from your history.'), findsOneWidget);
    });

    testWidgets('restores the row and shows the server message on 409', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [ended, other])
        ..reply('DELETE', '/calls/11', 409, {
          'message': 'You can remove a call after it has ended.',
        });
      await _pumpCalls(tester, api);

      await swipe(tester, 11);

      expect(api.sent('DELETE', '/calls/11'), hasLength(1));
      expect(row(11), findsOneWidget);
      expect(
        find.text('You can remove a call after it has ended.'),
        findsOneWidget,
      );
    });

    testWidgets('restores the row and shows a message on a network error', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [ended, other])
        ..on('DELETE', '/calls/11', (_) => throw const SocketException('down'));
      await _pumpCalls(tester, api);

      await swipe(tester, 11);

      expect(row(11), findsOneWidget);
      expect(find.text(_en.errorsNetwork), findsOneWidget);
    });

    testWidgets('ringing and ongoing calls cannot be swiped away', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [live, ended]);
      await _pumpCalls(tester, api);

      await swipe(tester, 13);

      expect(row(13), findsOneWidget);
      expect(api.sent('DELETE', '/calls/13'), isEmpty);
    });
  });

  group('clear history', () {
    test('the repository posts up_to_id and returns the server mark', () async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls/history/clear', 200, {
          'data': {'cleared_through_id': 9, 'cleared': true},
        });
      final h = CallHarness(adapter: api);
      expect(await h.repository.clearHistory(12), 9);
      expect(api.sent('POST', '/calls/history/clear').single.json, {
        'up_to_id': 12,
      });
      await h.dispose();
    });

    final ended = callJson(id: 11, status: 'ended', duration: 30)
      ..['peer'] = {'id': 9, 'name': 'Ananya', 'age': 24, 'role': 'girl'};
    final other = callJson(id: 12, status: 'ended', duration: 90)
      ..['peer'] = {'id': 10, 'name': 'Meera', 'age': 25, 'role': 'girl'};
    final live = callJson(id: 13, status: 'ongoing')
      ..['peer'] = {'id': 14, 'name': 'Kavya', 'age': 27, 'role': 'girl'};

    final clearButton = find.byKey(const ValueKey('calls-clear-history'));

    Future<void> settleRequests(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.pump(tick);
      }
      await tester.pumpAndSettle();
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(clearButton);
      await tester.pumpAndSettle();
      expect(find.text(_en.callsClearConfirmTitle), findsOneWidget);
      await tester.tap(find.text(_en.callsClearConfirm));
      await tester.pumpAndSettle();
      await settleRequests(tester);
    }

    testWidgets('confirm sends the newest id, reloads and shows a toast', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      var cleared = false;
      final api = _api(() => cleared ? const [] : [other, ended])
        ..on('POST', '/calls/history/clear', (_) {
          cleared = true;
          return FakeResponse.json(200, {
            'data': {'cleared_through_id': 12, 'cleared': true},
          });
        });
      await _pumpCalls(tester, api);
      expect(clearButton, findsOneWidget);
      expect(find.text(_en.callsClearAction), findsOneWidget);

      await confirm(tester);

      final request = api.sent('POST', '/calls/history/clear').single;
      expect(request.json['up_to_id'], 12);
      // The log is read again after the clear.
      expect(api.sent('GET', '/calls'), hasLength(2));
      expect(find.byKey(const ValueKey(11)), findsNothing);
      expect(find.byKey(const ValueKey(12)), findsNothing);
      expect(find.text(_en.callsToastCleared), findsOneWidget);
      // Nothing left: the button goes with the rows.
      expect(clearButton, findsNothing);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });

    testWidgets('a call still in progress stays after the clear', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      var cleared = false;
      final api = _api(() => cleared ? [live] : [live, other, ended])
        ..on('POST', '/calls/history/clear', (_) {
          cleared = true;
          return FakeResponse.json(200, {
            'data': {'cleared_through_id': 12, 'cleared': true},
          });
        });
      await _pumpCalls(tester, api);

      await confirm(tester);

      expect(api.sent('POST', '/calls/history/clear').single.json, {
        'up_to_id': 13,
      });
      expect(find.byKey(const ValueKey(13)), findsOneWidget);
      expect(find.byKey(const ValueKey(12)), findsNothing);
      expect(clearButton, findsOneWidget);
    });

    testWidgets('cancel sends nothing', (tester) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [other, ended]);
      await _pumpCalls(tester, api);

      await tester.tap(clearButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.commonActionCancel));
      await tester.pumpAndSettle();

      expect(api.sent('POST', '/calls/history/clear'), isEmpty);
      expect(api.sent('GET', '/calls'), hasLength(1));
      expect(find.byKey(const ValueKey(12)), findsOneWidget);
    });

    testWidgets('a refusal keeps the list and shows the message', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [other, ended])
        ..reply('POST', '/calls/history/clear', 429, {
          'message': 'Too many attempts.',
        });
      await _pumpCalls(tester, api);

      await confirm(tester);

      expect(find.byKey(const ValueKey(12)), findsOneWidget);
      expect(find.byKey(const ValueKey(11)), findsOneWidget);
      expect(find.text('Too many attempts.'), findsOneWidget);
      expect(find.text(_en.callsToastCleared), findsNothing);
      expect(api.sent('GET', '/calls'), hasLength(1));
      // It can be tried again.
      expect(clearButton, findsOneWidget);
    });

    testWidgets('the button is busy while the server answers', (tester) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [other, ended])
        ..hold('/calls/history/clear')
        ..reply('POST', '/calls/history/clear', 200, {
          'data': {'cleared_through_id': 12, 'cleared': true},
        });
      await _pumpCalls(tester, api);

      await tester.tap(clearButton);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.callsClearConfirm));
      await tester.pump();
      await tester.pump(tick);
      expect(tester.widget<TextButton>(clearButton).onPressed, isNull);

      api.release('/calls/history/clear');
      for (var i = 0; i < 10; i++) {
        await tester.pump(tick);
      }
      await tester.pump(const Duration(milliseconds: 200));
      expect(api.sent('POST', '/calls/history/clear'), hasLength(1));
    });

    testWidgets('hidden when the log is empty', (tester) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(tester, _api(() => []));
      expect(clearButton, findsNothing);
    });

    testWidgets('swipe to delete still works beside it', (tester) async {
      _ignoreTestFontOverflow();
      var hidden = false;
      final api = _api(() => [if (!hidden) ended, other])
        ..on('DELETE', '/calls/11', (_) {
          hidden = true;
          return FakeResponse.json(200, {
            'data': {'id': 11, 'hidden': true},
          });
        });
      await _pumpCalls(tester, api);
      await tester.drag(find.byKey(const ValueKey(11)), const Offset(-700, 0));
      await tester.pumpAndSettle();
      await settleRequests(tester);
      expect(api.sent('DELETE', '/calls/11'), hasLength(1));
      expect(api.sent('POST', '/calls/history/clear'), isEmpty);
      expect(clearButton, findsOneWidget);
    });
  });

  group('Calls page (new)', () {
    testWidgets('a girl sees the receive-calls note and no random card', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => []);
      await _pumpCalls(tester, api, role: 'girl');
      expect(find.text(_en.callsListReceiveTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('calls-random-card')), findsNothing);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });

    testWidgets('a caller sees the random card and calling being off', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = GatedHttpAdapter()..reply('GET', '/calls', 200, _page([]));
      final h = CallHarness(
        adapter: api,
        config: {
          'data': {'enabled': false},
        },
      );
      final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
      addTearDown(() {
        bloc.close();
        h.dispose();
      });
      await pumpApp(
        tester,
        const CallsPage(),
        providers: [
          BlocProvider<CallsBloc>.value(value: bloc),
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<CallAlertsBloc>.value(
            value: CallAlertsRig(h.repository).bloc,
          ),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('calls-random-card')), findsOneWidget);
      expect(find.text(_en.callsUnavailableTitle), findsOneWidget);
      final state = bloc.state as CallsLoaded;
      expect(state.callsUnavailable, isTrue);
    });

    testWidgets('tapping anywhere on the random card opens Random Call once', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final visits = <String?>[];
      final h = await _pumpCallsRouted(tester, _api(() => []), visits);
      // The title is not part of the Find button: the card itself handles it.
      await tester.tap(find.text(_en.callsListRandomTitle));
      await tester.tap(find.text(_en.callsListRandomTitle));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('random page'), findsOneWidget);
      expect(visits, ['video']);
      // The page places the call, not the card.
      expect(h.api.sent('POST', '/calls'), isEmpty);
    });

    testWidgets('the Find button inside the card opens Random Call', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final visits = <String?>[];
      await _pumpCallsRouted(tester, _api(() => []), visits);
      await tester.tap(find.text(_en.callsListFind));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('random page'), findsOneWidget);
      expect(visits, ['video']);
    });

    testWidgets('the random card does nothing while calling is off', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => []);
      final h = CallHarness(
        adapter: api,
        config: {
          'data': {'enabled': false},
        },
      );
      final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
      addTearDown(() {
        bloc.close();
        h.dispose();
      });
      await pumpApp(
        tester,
        const CallsPage(),
        providers: [
          BlocProvider<CallsBloc>.value(value: bloc),
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<CallAlertsBloc>.value(
            value: CallAlertsRig(h.repository).bloc,
          ),
        ],
      );
      await tester.pumpAndSettle();
      final states = <ActiveCallState>[];
      final sub = h.bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      await tester.tap(find.text(_en.callsListRandomTitle));
      await tester.tap(find.text(_en.callsListFind));
      await tester.pump();
      await tester.pump();
      expect(states.whereType<ActiveCallPreparing>(), isEmpty);
    });

    testWidgets('a failed history shows the reason with a retry', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      var fail = true;
      final api = GatedHttpAdapter()
        ..on(
          'GET',
          '/calls',
          (_) => fail
              ? FakeResponse.json(500, {'message': 'History is down.'})
              : FakeResponse.json(200, _page([])),
        );
      await _pumpCalls(tester, api);
      expect(find.text('History is down.'), findsOneWidget);
      fail = false;
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text('History is down.'), findsNothing);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });
  });

  group('Calls page redesign', () {
    testWidgets('no connection shows Network Not Available; Retry reloads', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      var offline = true;
      final api = GatedHttpAdapter()
        ..on(
          'GET',
          '/calls',
          (_) => offline
              ? throw const SocketException('down')
              : FakeResponse.json(200, _page([])),
        );
      await _pumpCalls(tester, api);
      expect(find.text(_en.networkUnavailableMessage), findsOneWidget);
      expect(find.text(_en.callsListHistoryUnavailable), findsNothing);
      expect(find.byKey(const ValueKey('calls-random-card')), findsNothing);
      offline = false;
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text(_en.networkUnavailableMessage), findsNothing);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });

    testWidgets('a boy sees All, Outgoing and Missed, not Incoming', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(tester, _api(() => []));
      expect(_tab(CallKindFilter.all), findsOneWidget);
      expect(_tab(CallKindFilter.outgoing), findsOneWidget);
      expect(_tab(CallKindFilter.missed), findsOneWidget);
      expect(_tab(CallKindFilter.incoming), findsNothing);
      expect(find.text(_en.callsFilterIncoming), findsNothing);
    });

    testWidgets('a girl sees All, Incoming and Missed, not Outgoing', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(tester, _api(() => []), role: 'girl');
      expect(_tab(CallKindFilter.all), findsOneWidget);
      expect(_tab(CallKindFilter.incoming), findsOneWidget);
      expect(_tab(CallKindFilter.missed), findsOneWidget);
      expect(_tab(CallKindFilter.outgoing), findsNothing);
      expect(find.text(_en.callsFilterOutgoing), findsNothing);
    });

    test('forRole lists the tabs per role', () {
      expect(CallKindFilter.forRole(receivesCalls: true), [
        CallKindFilter.all,
        CallKindFilter.incoming,
        CallKindFilter.missed,
      ]);
      expect(CallKindFilter.forRole(receivesCalls: false), [
        CallKindFilter.all,
        CallKindFilter.outgoing,
        CallKindFilter.missed,
      ]);
    });

    testWidgets('a boy: Missed shows only unanswered calls, Outgoing only '
        'answered ones', (tester) async {
      _ignoreTestFontOverflow();
      // Tall, so the lazy list builds every row.
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final api = _api(
        () => [_answered(21), _unanswered(22), _answered(23), _unanswered(24)],
      );
      await _pumpCalls(tester, api);
      expect(find.byType(Dismissible), findsNWidgets(4));

      await tester.tap(_tab(CallKindFilter.missed));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(22)), findsOneWidget);
      expect(find.byKey(const ValueKey(24)), findsOneWidget);
      expect(find.byType(Dismissible), findsNWidgets(2));
      expect(find.byIcon(Icons.phone_missed_rounded), findsNWidgets(2));

      await tester.tap(_tab(CallKindFilter.outgoing));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(21)), findsOneWidget);
      expect(find.byKey(const ValueKey(23)), findsOneWidget);
      expect(find.byType(Dismissible), findsNWidgets(2));
      expect(
        find.descendant(
          of: find.byType(CallHistoryTile),
          matching: find.byIcon(Icons.phone_forwarded_rounded),
        ),
        findsNWidgets(2),
      );

      await tester.tap(_tab(CallKindFilter.all));
      await tester.pumpAndSettle();
      expect(find.byType(Dismissible), findsNWidgets(4));
    });

    testWidgets('a girl: Incoming shows answered incoming, Missed the rest', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(
        () => [
          _answered(31, direction: 'incoming'),
          _unanswered(32, direction: 'incoming'),
        ],
      );
      await _pumpCalls(tester, api, role: 'girl');
      await tester.tap(_tab(CallKindFilter.incoming));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(31)), findsOneWidget);
      expect(find.byKey(const ValueKey(32)), findsNothing);
      await tester.tap(_tab(CallKindFilter.missed));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey(32)), findsOneWidget);
      expect(find.byKey(const ValueKey(31)), findsNothing);
    });

    testWidgets('the details dialog reports and blocks the other member', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final blocks = <BlockTarget>[];
      final reports = <int>[];
      final api = _api(() => [_answered(51)]);
      await _pumpCalls(
        tester,
        api,
        reportSheet: (context, target) async {
          reports.add(target.userId);
          return null;
        },
        blockSheet: (context, target) async {
          blocks.add(target);
          return BlockScope.all;
        },
      );
      await tester.tap(find.byKey(const ValueKey(51)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('call-details-report')));
      await tester.pumpAndSettle();
      expect(reports, [151]);

      await tester.tap(find.byKey(const ValueKey(51)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('call-details-block')));
      await tester.pumpAndSettle();
      expect(blocks.single.userId, 151);
      expect(blocks.single.name, 'Ananya');
    });

    testWidgets('a row shows the name, kind badge and duration chip; '
        'tapping opens the details', (tester) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [_answered(41), _unanswered(42)]);
      await _pumpCalls(tester, api);

      // The other member's name is each row's title; the badge tells the kind.
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('Peer42'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CallHistoryTile),
          matching: find.byIcon(Icons.phone_forwarded_rounded),
        ),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.phone_missed_rounded), findsOneWidget);
      expect(find.text('2m 15s'), findsOneWidget);
      // Only the answered call has a chip.
      expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);

      await tester.tap(find.byKey(const ValueKey(41)));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Ananya'),
        ),
        findsOneWidget,
      );
      // The kind and outcome live in the details.
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining(_en.callsKindOutgoing),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text(_en.commonActionClose));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('a girl sees the receive card and no Find button', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(tester, _api(() => []), role: 'girl');
      expect(find.byKey(const ValueKey('calls-receive-card')), findsOneWidget);
      expect(find.text(_en.callsListReceiveEyebrow), findsOneWidget);
      expect(_en.callsListReceiveEyebrow, 'STAY ONLINE');
      expect(find.text(_en.callsListReceiveTitle), findsOneWidget);
      expect(find.text(_en.callsListReceiveMessage), findsOneWidget);
      expect(find.text(_en.callsListFind), findsNothing);
      expect(find.byKey(const ValueKey('calls-random-card')), findsNothing);
      expect(find.text(_en.callsListLiveTitle), findsOneWidget);
    });

    testWidgets('a boy sees the random card with Find and no receive card', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(tester, _api(() => []));
      expect(find.byKey(const ValueKey('calls-random-card')), findsOneWidget);
      expect(find.text(_en.callsListFind), findsOneWidget);
      expect(find.byKey(const ValueKey('calls-receive-card')), findsNothing);
    });

    for (final role in ['boy', 'girl']) {
      for (final scale in [1.5, 2.0]) {
        testWidgets('$role at text scale $scale on a 360 dp screen does not '
            'overflow the filters or rows', (tester) async {
          tester.view.physicalSize = const Size(360, 2400);
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(() {
            tester.view.reset();
            tester.platformDispatcher.clearAllTestValues();
          });
          final dir = role == 'girl' ? 'incoming' : 'outgoing';
          final api = _api(
            () => [
              _answered(51, direction: dir, duration: 3900),
              _unanswered(52, direction: dir),
            ],
          );
          await _pumpCalls(tester, api, role: role);
          expect(find.byType(Dismissible), findsNWidgets(2));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('call again from the log', () {
    Map<String, Object?> row(
      int id, {
      String type = 'video',
      String status = 'ended',
      Object? options = const {'audio': true, 'video': true},
    }) =>
        callJson(id: id, status: status, type: type, answered: true)
          ..['peer'] = {
            'id': 100 + id,
            'name': 'Peer$id',
            'age': 24,
            'photo': null,
            'role': 'girl',
            'call_options': options,
          };

    final audio = find.byKey(const ValueKey('call-again-audio'));
    final video = find.byKey(const ValueKey('call-again-video'));

    testWidgets('offers every allowed type, whatever the call type, and '
        'starts the chosen one', (tester) async {
      _ignoreTestFontOverflow();
      final (h, _) = await _pumpCalls(
        tester,
        _api(
          () => [
            row(1, type: 'audio'),
            row(2, options: {'audio': false, 'video': true}),
            row(3, options: null),
            row(4, status: 'ongoing'),
            row(5, options: {'audio': false, 'video': false}),
          ],
        ),
      );
      // Row 1 has both buttons, row 2 only video; rows 3-5 none.
      expect(audio, findsOneWidget);
      expect(video, findsNWidgets(2));
      final requests = <StartCallRequest>[];
      final sub = h.bloc.stream.listen((state) {
        if (state is ActiveCallPreparing) requests.add(state.request);
      });
      addTearDown(sub.cancel);
      await tester.tap(audio);
      await tester.pump();
      expect(requests, hasLength(1));
      expect(requests.single.type, CallType.audio);
      expect(requests.single.target, const CallTarget.callee(101));
      expect(requests.single.peerName, 'Peer1');
    });

    testWidgets('a video-only member starts a video call from an audio row', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final (h, _) = await _pumpCalls(
        tester,
        _api(
          () => [
            row(2, type: 'audio', options: {'audio': false, 'video': true}),
          ],
        ),
      );
      expect(audio, findsNothing);
      final requests = <StartCallRequest>[];
      final sub = h.bloc.stream.listen((state) {
        if (state is ActiveCallPreparing) requests.add(state.request);
      });
      addTearDown(sub.cancel);
      await tester.tap(video);
      await tester.pump();
      expect(requests.single.type, CallType.video);
    });

    testWidgets('never shows for a girl viewer (null options)', (tester) async {
      _ignoreTestFontOverflow();
      await _pumpCalls(
        tester,
        _api(() => [row(1, options: null)]),
        role: 'girl',
      );
      expect(audio, findsNothing);
      expect(video, findsNothing);
    });
  });
}
