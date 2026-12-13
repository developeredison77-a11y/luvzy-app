// The Calls page call log: infinite scroll (20 per page, newest first),
// one request in flight, skeleton footer, inline retry, the client-side
// filter, hiding without a reload and realtime head merges.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_alerts/presentation/bloc/call_alerts_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_event.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_state.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/pages/calls_page.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/widgets/call_history_tile.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart'
    show CallRecord;
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/calls/call_alerts_fakes.dart';
import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

const _perPage = 20;

/// A fake `GET /calls`: [total] ended calls, ids [total] down to 1, 20 per
/// page. [onPage] can hold or fail a page.
class _Server {
  _Server(this.total);

  int total;
  Future<FakeResponse?> Function(int page)? onPage;
  final pages = <int>[];

  Map<String, Object?> _call(int id, {bool incoming = false}) => callJson(
    id: id,
    status: 'ended',
    duration: 30,
    direction: incoming ? 'incoming' : 'outgoing',
  )..['peer'] = {'id': 1000 + id, 'name': 'Peer$id', 'age': 24, 'role': 'girl'};

  Future<FakeResponse> handle(RecordedRequest request) async {
    final page = int.parse(request.uri.queryParameters['page'] ?? '1');
    pages.add(page);
    final custom = await onPage?.call(page);
    if (custom != null) return custom;
    final last = (total / _perPage).ceil().clamp(1, 1 << 30);
    final first = total - (page - 1) * _perPage;
    final ids = [
      for (var id = first; id > first - _perPage && id >= 1; id--) id,
    ];
    return FakeResponse.json(200, {
      'data': [for (final id in ids) _call(id)],
      'meta': {'current_page': page, 'last_page': last},
    });
  }
}

GatedHttpAdapter _adapter(_Server server) =>
    GatedHttpAdapter()..on('GET', '/calls', server.handle);

void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// Lets fake-time requests finish (Dio completes through zero-length timers).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(tick);
  }
  await tester.pumpAndSettle();
}

Future<(CallHarness, CallsBloc)> _pump(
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
      BlocProvider<CallAlertsBloc>.value(
        value: CallAlertsRig(h.repository).bloc,
      ),
    ],
  );
  await _settle(tester);
  return (h, bloc);
}

Future<void> _scrollDown(WidgetTester tester, [double by = 3000]) async {
  await tester.drag(find.byType(CustomScrollView), Offset(0, -by));
  await tester.pump();
}

List<int> _ids(CallsBloc bloc) {
  final state = bloc.state as CallsLoaded;
  return (state.history as CallsSectionReady<List<CallRecord>>).value
      .map((call) => call.id)
      .toList();
}

void main() {
  group('call log infinite scroll', () {
    testWidgets('loads the first page only, then the next one near the end', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final server = _Server(60);
      final (_, bloc) = await _pump(tester, _adapter(server));
      expect(server.pages, [1]);
      expect(_ids(bloc), hasLength(20));
      expect(find.text(_en.discoveryListTryAgain), findsNothing);

      await _scrollDown(tester);
      await _settle(tester);
      expect(server.pages, [1, 2]);
      expect(_ids(bloc), hasLength(40));
    });

    testWidgets('rapid scrolling keeps one request in flight and shows the '
        'skeleton footer', (tester) async {
      _ignoreTestFontOverflow();
      final server = _Server(60);
      final gate = Completer<void>();
      server.onPage = (page) async {
        if (page == 2) await gate.future;
        return null;
      };
      final (_, bloc) = await _pump(tester, _adapter(server));

      for (var i = 0; i < 5; i++) {
        await _scrollDown(tester);
        await tester.pump(tick);
      }
      expect(server.pages.where((p) => p == 2), hasLength(1));
      expect((bloc.state as CallsLoaded).historyLoadingMore, isTrue);
      expect(find.byType(LoadingSkeleton), findsNWidgets(2));
      // The rows already shown stay while the next page loads.
      expect(_ids(bloc), hasLength(20));

      gate.complete();
      await _settle(tester);
      expect(_ids(bloc), hasLength(40));
      expect(find.byType(LoadingSkeleton), findsNothing);
    });

    testWidgets('a failed page shows the reason and Try again, then appends', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final server = _Server(60);
      var fail = true;
      server.onPage = (page) async => page == 2 && fail
          ? FakeResponse.json(500, {'message': 'Page is down.'})
          : null;
      final (_, bloc) = await _pump(tester, _adapter(server));

      await _scrollDown(tester);
      await _settle(tester);
      await _scrollDown(tester);
      await _settle(tester);
      // Auto-load paused: the failed page was asked for once.
      expect(server.pages.where((p) => p == 2), hasLength(1));
      expect(find.text('Page is down.'), findsOneWidget);
      expect(_ids(bloc), hasLength(20));

      fail = false;
      await tester.ensureVisible(find.text(_en.discoveryListTryAgain));
      await tester.tap(find.text(_en.discoveryListTryAgain));
      await _settle(tester);
      expect(find.text('Page is down.'), findsNothing);
      expect(_ids(bloc), hasLength(40));
    });

    testWidgets('stops at the last page', (tester) async {
      _ignoreTestFontOverflow();
      final server = _Server(30);
      final (_, bloc) = await _pump(tester, _adapter(server));
      await _scrollDown(tester);
      await _settle(tester);
      await _scrollDown(tester);
      await _settle(tester);
      expect(server.pages, [1, 2]);
      expect(_ids(bloc), hasLength(30));
      expect((bloc.state as CallsLoaded).historyHasMore, isFalse);
    });

    testWidgets('a short filtered list keeps loading until it ends', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      // Every call is an unanswered outgoing one, so Outgoing never matches: the page chains
      // through all pages and then stops.
      final server = _Server(50);
      final (_, bloc) = await _pump(tester, _adapter(server));
      await tester.tap(find.text(_en.callsFilterOutgoing));
      await _settle(tester);
      expect(server.pages, [1, 2, 3]);
      expect(_ids(bloc), hasLength(50));
      expect(find.byType(CallHistoryTile), findsNothing);
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
    });

    testWidgets('an empty log shows the empty note and requests nothing more', (
      tester,
    ) async {
      _ignoreTestFontOverflow();
      final server = _Server(0);
      await _pump(tester, _adapter(server), role: 'girl');
      expect(find.text(_en.callsListHistoryEmptyTitle), findsOneWidget);
      expect(find.text(_en.callsListReceiveTitle), findsOneWidget);
      expect(server.pages, [1]);
    });
  });

  group('call log bloc', () {
    test('200+ rows load page by page without duplicates', () async {
      final server = _Server(235);
      final api = _adapter(server);
      final h = CallHarness(adapter: api);
      final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
      addTearDown(() async {
        await bloc.close();
        await h.dispose();
      });
      await bloc.stream.firstWhere(
        (s) =>
            s is CallsLoaded &&
            s.history is CallsSectionReady<List<CallRecord>>,
      );
      // Like the scroll trigger: ask again once the last page has landed. A
      // request made while one is in flight is ignored.
      for (var loaded = 20; loaded < 235; loaded += 20) {
        bloc.add(const CallHistoryMoreRequested());
        bloc.add(const CallHistoryMoreRequested());
        await bloc.stream.firstWhere(
          (s) =>
              s is CallsLoaded &&
              !s.historyLoadingMore &&
              _ids(bloc).length > loaded,
        );
      }
      final ids = _ids(bloc);
      expect(ids, hasLength(235));
      expect(ids.toSet(), hasLength(235));
      expect(ids.first, 235);
      expect(ids.last, 1);
      expect(server.pages, [for (var p = 1; p <= 12; p++) p]);
    });

    test('a realtime insert merges into the head and loses no row', () async {
      final server = _Server(60);
      final api = _adapter(server);
      final h = CallHarness(adapter: api);
      final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
      addTearDown(() async {
        await bloc.close();
        await h.dispose();
      });
      await bloc.stream.firstWhere(
        (s) =>
            s is CallsLoaded &&
            s.history is CallsSectionReady<List<CallRecord>>,
      );
      bloc.add(const CallHistoryMoreRequested());
      await bloc.stream.firstWhere(
        (s) => s is CallsLoaded && _ids(bloc).length == 40,
      );

      server.total = 61;
      bloc.add(const CallHistoryChanged());
      await bloc.stream.firstWhere(
        (s) => s is CallsLoaded && _ids(bloc).length == 41,
      );
      final ids = _ids(bloc);
      expect(ids.first, 61);
      expect(ids.toSet(), hasLength(41));
      expect(ids.last, 21);
      // The merge asked for page 1 only.
      expect(server.pages, [1, 2, 1]);
    });

    test('hiding a call removes it without reloading the log', () async {
      final server = _Server(30);
      final api = _adapter(server)
        ..reply('DELETE', '/calls/30', 200, {
          'data': {'id': 30, 'hidden': true},
        });
      final h = CallHarness(adapter: api);
      final bloc = callsBlocFor(h.repository)..add(const CallsStarted());
      addTearDown(() async {
        await bloc.close();
        await h.dispose();
      });
      await bloc.stream.firstWhere(
        (s) =>
            s is CallsLoaded &&
            s.history is CallsSectionReady<List<CallRecord>>,
      );
      final call =
          (((bloc.state as CallsLoaded).history
                  as CallsSectionReady<List<CallRecord>>)
              .value
              .first);
      bloc.add(CallHideRequested(call));
      await bloc.stream.firstWhere(
        (s) => s is CallsLoaded && s.hiding.isEmpty && !_ids(bloc).contains(30),
      );
      expect(server.pages, [1]);
      expect(_ids(bloc), hasLength(19));
    });
  });
}
