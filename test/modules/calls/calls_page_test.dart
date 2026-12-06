// Port of test/call_history_test.dart (7 scenarios: repository hide and the
// call log's swipe-to-remove) plus new tests for the Calls page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_state.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/pages/calls_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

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
      ..reply('GET', '/home/random-call-profiles', 200, {'data': []})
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
    const CallsPage(),
    providers: [
      BlocProvider<CallsBloc>.value(value: bloc),
      BlocProvider<ActiveCallBloc>.value(value: h.bloc),
    ],
  );
  await tester.pumpAndSettle();
  return (h, bloc);
}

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

    Future<void> swipe(WidgetTester tester, String name) async {
      await tester.drag(
        find.ancestor(of: find.text(name), matching: find.byType(Dismissible)),
        const Offset(-700, 0),
      );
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
      expect(find.text('Ananya'), findsOneWidget);

      await swipe(tester, 'Ananya');

      expect(api.sent('DELETE', '/calls/11'), hasLength(1));
      expect(find.text('Ananya'), findsNothing);
      expect(find.text('Meera'), findsOneWidget);
      // The history was reloaded from the server, not just filtered locally.
      expect(api.sent('GET', '/calls').length, greaterThanOrEqualTo(2));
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

      await swipe(tester, 'Ananya');

      expect(api.sent('DELETE', '/calls/11'), hasLength(1));
      expect(find.text('Ananya'), findsOneWidget);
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

      await swipe(tester, 'Ananya');

      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text(_en.errorsNetwork), findsOneWidget);
    });

    testWidgets('ringing and ongoing calls cannot be swiped away', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => [live, ended]);
      await _pumpCalls(tester, api);

      await swipe(tester, 'Kavya');

      expect(find.text('Kavya'), findsOneWidget);
      expect(api.sent('DELETE', '/calls/13'), isEmpty);
    });
  });

  group('Calls page (new)', () {
    testWidgets('a girl sees the receive-calls note and no host list', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => []);
      await _pumpCalls(tester, api, role: 'girl');
      expect(find.text(_en.callsListReceiveTitle), findsOneWidget);
      expect(find.text(_en.callsListAvailableTitle), findsNothing);
      expect(api.sent('GET', '/home/random-call-profiles'), isEmpty);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });

    testWidgets('a caller sees hosts online and calling being off', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = GatedHttpAdapter()
        ..reply('GET', '/home/random-call-profiles', 200, {
          'data': [
            {
              'profile_key': 'k1',
              'name': 'Meera',
              'age': 25,
              'coins_per_minute_video': 40,
              'coins_per_minute_audio': 20,
            },
          ],
        })
        ..reply('GET', '/calls', 200, _page([]));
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
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Meera, 25'), findsOneWidget);
      expect(find.text(_en.callsUnavailableTitle), findsOneWidget);
      // Both lists were asked, and the audio one is merged in.
      expect(api.sent('GET', '/home/random-call-profiles'), hasLength(2));
      final state = bloc.state as CallsLoaded;
      expect(state.callsUnavailable, isTrue);
      final button = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.videocam_outlined),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('tapping anywhere on the random card starts one call', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final api = _api(() => []);
      final (h, _) = await _pumpCalls(tester, api);
      final states = <ActiveCallState>[];
      final sub = h.bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      // The title is not part of the Find button: the card itself handles it.
      await tester.tap(find.text(_en.callsListRandomTitle));
      await tester.tap(find.text(_en.callsListRandomTitle));
      await tester.pump();
      await tester.pump();
      expect(states.whereType<ActiveCallPreparing>(), hasLength(1));
    });

    testWidgets('the Find button inside the card starts one call', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final (h, _) = await _pumpCalls(tester, _api(() => []));
      final states = <ActiveCallState>[];
      final sub = h.bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      await tester.tap(find.text(_en.callsListFind));
      await tester.pump();
      await tester.pump();
      expect(states.whereType<ActiveCallPreparing>(), hasLength(1));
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
        ..reply('GET', '/home/random-call-profiles', 200, {'data': []})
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
}
