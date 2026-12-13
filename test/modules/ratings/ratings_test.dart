// The host's ratings page: parsing, states (loading, empty, list, error and
// retry, not a host), infinite scroll, pull to refresh and realtime refresh.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/ratings/data/datasources/ratings_remote_data_source.dart';
import 'package:luvzy_app/modules/ratings/data/repositories/ratings_repository_impl.dart';
import 'package:luvzy_app/modules/ratings/domain/usecases/get_host_ratings.dart';
import 'package:luvzy_app/modules/ratings/domain/usecases/watch_ratings_changes.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/bloc/ratings_bloc.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/bloc/ratings_event.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/bloc/ratings_state.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/pages/ratings_page.dart';
import 'package:luvzy_app/modules/ratings/ratings/presentation/widgets/ratings_skeletons.dart';
import 'package:luvzy_app/shared/widgets/empty_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

Map<String, Object?> _row(int id) => {
  'call_id': id,
  'stars': id % 5 + 1,
  'comment': 'Comment $id',
  'created_at': '2026-11-10T10:00:00+05:30',
  'call_type': id.isEven ? 'video' : 'audio',
  'duration_seconds': 135,
  'rater': id == 3 ? null : {'name': 'Rohan $id', 'photo': null},
};

Map<String, Object?> _summary({double? average = 3.4, int total = 5}) => {
  'average': average,
  'total': total,
  'distribution': {'1': 1, '2': 0, '3': 1, '4': 2, '5': 1},
};

/// Serves ids [count()]..1 newest first, [per] a page.
FakeHandler _pages(int Function() count, {int per = 20}) => (request) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final total = count();
  final last = (total / per).ceil().clamp(1, 1 << 30);
  final ids = [for (var id = total; id >= 1; id--) id];
  return FakeResponse.json(200, {
    'summary': _summary(total: total),
    'data': [for (final id in ids.skip((page - 1) * per).take(per)) _row(id)],
    'meta': {
      'current_page': page,
      'last_page': last,
      'per_page': per,
      'total': total,
    },
  });
};

class _Rig {
  _Rig(this.kit)
    : repository = RatingsRepositoryImpl(
        RatingsRemoteDataSource(kit.api),
        kit.hub,
      );

  final ModuleTestKit kit;
  final RatingsRepositoryImpl repository;

  RatingsBloc bloc() => RatingsBloc(
    getRatings: GetHostRatings(repository),
    watchChanges: WatchRatingsChanges(repository),
  );

  List<int> get pages => [
    for (final r in kit.adapter.sent('GET', '/host/ratings'))
      int.parse(r.uri.queryParameters['page'] ?? '1'),
  ];
}

Future<_Rig> _pump(
  WidgetTester tester, {
  FakeHandler? handler,
  bool tall = false,
}) async {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    // The test font is wider than the real one.
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
  if (tall) useTallScreen(tester);
  final rig = _Rig(ModuleTestKit());
  rig.kit.adapter.on('GET', '/host/ratings', handler ?? _pages(() => 5));
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await rig.kit.dispose();
  });
  await pumpApp(
    tester,
    BlocProvider<RatingsBloc>(
      create: (_) => rig.bloc()..add(const RatingsStarted()),
      child: const RatingsPage(),
    ),
    mediaAuth: testMediaAuth(),
  );
  await tester.pumpAndSettle();
  return rig;
}

RatingsBloc _bloc(WidgetTester tester) =>
    tester.element(find.byType(RatingsPage)).read<RatingsBloc>();

void main() {
  testWidgets('shows a skeleton while loading', (tester) async {
    final gate = Completer<void>();
    final rig = _Rig(ModuleTestKit());
    rig.kit.adapter.on('GET', '/host/ratings', (request) async {
      await gate.future;
      return _pages(() => 5)(request);
    });
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await rig.kit.dispose();
    });
    await pumpApp(
      tester,
      BlocProvider<RatingsBloc>(
        create: (_) => rig.bloc()..add(const RatingsStarted()),
        child: const RatingsPage(),
      ),
      mediaAuth: testMediaAuth(),
    );
    await tester.pump();
    expect(find.byType(RatingsSkeleton), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(RatingsSkeleton), findsNothing);
  });

  testWidgets('shows the server totals, distribution bars and the rows', (
    tester,
  ) async {
    await _pump(tester, tall: true);
    expect(find.text('3.4'), findsOneWidget);
    expect(find.text('5 ratings'), findsOneWidget);
    expect(find.byKey(const ValueKey('ratings-bar-4')), findsOneWidget);
    // The widest bar is the star count with the most ratings (2 of 2).
    final full = tester.getSize(find.byKey(const ValueKey('ratings-bar-4')));
    final half = tester.getSize(find.byKey(const ValueKey('ratings-bar-5')));
    expect(half.width, closeTo(full.width / 2, 1));
    expect(find.text(_en.ratingsHistoryHeading), findsOneWidget);
    expect(find.text('Rohan 5'), findsOneWidget);
    expect(find.text('Comment 5'), findsOneWidget);
    // A rating without a rater shows the member fallback.
    expect(find.text(_en.callsMemberFallback), findsOneWidget);
    expect(find.textContaining('Audio call · 2m 15s'), findsWidgets);
  });

  testWidgets('no ratings yet: an empty state with no average', (tester) async {
    await _pump(
      tester,
      handler: (_) => FakeResponse.json(200, {
        'summary': {
          'average': null,
          'total': 0,
          'distribution': {'1': 0, '2': 0, '3': 0, '4': 0, '5': 0},
        },
        'data': <Object?>[],
        'meta': {'current_page': 1, 'last_page': 1, 'per_page': 20, 'total': 0},
      }),
    );
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_en.ratingsEmptyTitle), findsWidgets);
    expect(find.text('—'), findsOneWidget);
  });

  testWidgets('a failed load shows the error and Retry loads again', (
    tester,
  ) async {
    var fail = true;
    await _pump(
      tester,
      handler: (request) => fail
          ? FakeResponse.json(500, {'message': 'Boom.'})
          : _pages(() => 5)(request) as FakeResponse,
    );
    expect(find.text('Boom.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text('Boom.'), findsNothing);
    expect(find.text('3.4'), findsOneWidget);
  });

  testWidgets('a member who is not a host sees the hosts-only note', (
    tester,
  ) async {
    await _pump(
      tester,
      handler: (_) => FakeResponse.json(403, {'message': 'Not allowed.'}),
    );
    expect(find.text(_en.ratingsHostsOnlyTitle), findsOneWidget);
    expect(find.text(_en.commonActionRetry), findsNothing);
  });

  group('paging', () {
    Future<void> drag(WidgetTester tester, [int times = 4]) async {
      for (var i = 0; i < times; i++) {
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -3000),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
    }

    testWidgets('loads the next pages while scrolling, one at a time, until '
        'the end', (tester) async {
      final gate = Completer<void>();
      final rig = await _pump(
        tester,
        handler: (request) async {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          if (page == 2) await gate.future;
          return _pages(() => 45)(request);
        },
      );
      expect(rig.pages, [1]);
      await drag(tester);
      expect(rig.pages, [1, 2]);
      expect((_bloc(tester).state as RatingsLoaded).loadingMore, isTrue);
      expect(find.byType(RatingsRowsSkeleton), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      await drag(tester, 8);
      expect(rig.pages, [1, 2, 3]);
      final loaded = _bloc(tester).state as RatingsLoaded;
      expect(loaded.items, hasLength(45));
      expect(loaded.hasMore, isFalse);
      expect({for (final r in loaded.items) r.callId}, hasLength(45));
    });

    testWidgets('a failed next page shows an inline retry; the rows stay', (
      tester,
    ) async {
      var failPage2 = true;
      final rig = await _pump(
        tester,
        handler: (request) {
          final page = int.parse(request.uri.queryParameters['page'] ?? '1');
          if (page == 2 && failPage2) {
            return FakeResponse.json(500, {'message': 'Page broke.'});
          }
          return _pages(() => 45)(request) as FakeResponse;
        },
      );
      await drag(tester);
      expect(find.text('Page broke.'), findsOneWidget);
      expect((_bloc(tester).state as RatingsLoaded).items, hasLength(20));
      failPage2 = false;
      await tester.tap(find.text(_en.discoveryListTryAgain));
      await tester.pumpAndSettle();
      expect(rig.pages.where((p) => p == 2), hasLength(2));
      expect((_bloc(tester).state as RatingsLoaded).items, hasLength(40));
    });
  });

  testWidgets('pull to refresh starts over from page 1', (tester) async {
    var count = 25;
    final rig = await _pump(tester, handler: (r) => _pages(() => count)(r));
    count = 30;
    final done = Completer<void>();
    _bloc(tester).add(RatingsRefreshRequested(done: done));
    await tester.pumpAndSettle();
    expect(done.isCompleted, isTrue);
    expect(rig.pages, [1, 1]);
    final loaded = _bloc(tester).state as RatingsLoaded;
    expect(loaded.summary.total, 30);
    expect(loaded.items.first.callId, 30);
  });

  testWidgets('a realtime earnings change brings the new rating in', (
    tester,
  ) async {
    var count = 5;
    final rig = await _pump(tester, handler: (r) => _pages(() => count)(r));
    expect(find.text('5 ratings'), findsOneWidget);
    count = 6;
    rig.kit.pushUpdate(['earnings']);
    await letRealtimeArriveUntil(
      tester,
      () => (_bloc(tester).state as RatingsLoaded).summary.total == 6,
    );
    final loaded = _bloc(tester).state as RatingsLoaded;
    expect(loaded.summary.total, 6);
    expect(loaded.items.first.callId, 6);
    expect(loaded.items, hasLength(6));
    expect(find.text('6 ratings'), findsOneWidget);
  });

  testWidgets('another realtime resource does not reload', (tester) async {
    final rig = await _pump(tester);
    rig.kit.pushUpdate(['chat']);
    await letRealtimeArrive(tester);
    expect(rig.pages, [1]);
  });
}
