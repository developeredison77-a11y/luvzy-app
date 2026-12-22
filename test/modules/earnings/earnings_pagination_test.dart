// Infinite scroll on the earnings page: two tabs (activity, withdrawals), each
// with its own auto-load, one request in flight, skeleton footer, inline
// retry, end of list, lazy first load of the withdrawals tab, an anchored
// merge for realtime updates and a reset on pull to refresh.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_bloc.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_event.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/bloc/earnings_state.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/pages/earnings_page.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/widgets/activity_tiles.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';
import 'package:luvzy_app/shared/widgets/empty_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/earnings/earnings_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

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

Map<String, Object?> _transaction(int id) => {
  'transaction_id': 't$id',
  'type': 'chat',
  'host_earnings': 1000 + id,
  'finalized_amount': 1000 + id,
  'date': '2026-11-10T10:00:00+05:30',
  'interaction_reference': 'call:$id',
};

/// Serves ids [count]..1 (newest first) in pages of 10; [answer] may delay
/// or fail a page.
FakeHandler _pages(
  int Function() count,
  Map<String, Object?> Function(int id) row, {
  Future<FakeResponse?> Function(int page)? answer,
}) => (request) async {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final custom = await answer?.call(page);
  if (custom != null) return custom;
  final total = count();
  final last = (total / 10).ceil().clamp(1, 1 << 30);
  final ids = [for (var id = total; id >= 1; id--) id];
  return FakeResponse.json(200, {
    'data': {
      'data': [for (final id in ids.skip((page - 1) * 10).take(10)) row(id)],
      'current_page': page,
      'last_page': last,
    },
  });
};

class _Rig {
  _Rig(this.tester, this.rig);

  final WidgetTester tester;
  final EarningsRig rig;

  EarningsBloc get bloc =>
      tester.element(find.byType(EarningsPage)).read<EarningsBloc>();

  EarningsLoaded get loaded => bloc.state as EarningsLoaded;

  List<int> pages(String path) => [
    for (final r in rig.adapter.sent('GET', path))
      int.parse(r.uri.queryParameters['page'] ?? '1'),
  ];

  List<int> get transactionPages => pages('/host/earnings/transactions');
  List<int> get withdrawalPages => pages('/host/withdrawals');

  Future<void> drag([int times = 4]) async {
    for (var i = 0; i < times; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  /// Drags the page until [target] is on screen (a built row can still sit
  /// below the fold).
  Future<void> scrollTo(Finder target) async {
    for (var i = 0; i < 60; i++) {
      // Not built means far above the viewport: drag back up.
      final y = target.evaluate().isEmpty ? -1.0 : tester.getCenter(target).dy;
      if (y > 100 && y < 500) break;
      await tester.drag(
        find.byType(CustomScrollView),
        Offset(0, y >= 500 ? -250 : 700),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> openWithdrawals() async {
    await scrollTo(find.text(_en.earningsWithdrawalsHeading));
    await tester.tap(find.text(_en.earningsWithdrawalsHeading));
    await tester.pumpAndSettle();
  }

  Future<void> openActivity() async {
    await scrollTo(find.text(_en.earningsActivityHeading));
    await tester.tap(find.text(_en.earningsActivityHeading));
    await tester.pumpAndSettle();
  }
}

Future<_Rig> _pump(
  WidgetTester tester, {
  int transactions = 35,
  int withdrawals = 25,
  FakeHandler? transactionsHandler,
  FakeHandler? withdrawalsHandler,
  bool tall = false,
  int Function()? transactionCount,
  int Function()? withdrawalCount,
}) async {
  _ignoreTestFontOverflow();
  if (tall) useTallScreen(tester);
  final rig = EarningsRig(ModuleTestKit());
  stubHostEarnings(rig.adapter);
  rig.adapter
    ..on(
      'GET',
      '/host/earnings/transactions',
      transactionsHandler ??
          _pages(transactionCount ?? () => transactions, _transaction),
    )
    ..on(
      'GET',
      '/host/withdrawals',
      withdrawalsHandler ??
          _pages(
            withdrawalCount ?? () => withdrawals,
            (id) => withdrawalJson(id, '$id.00', 'completed'),
          ),
    );
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    await rig.kit.dispose();
  });
  await pumpApp(
    tester,
    BlocProvider<EarningsBloc>(
      create: (_) => rig.earningsBloc()..add(const EarningsStarted()),
      child: const EarningsPage(),
    ),
    mediaAuth: testMediaAuth(),
  );
  await tester.pumpAndSettle();
  return _Rig(tester, rig);
}

void main() {
  testWidgets('loads the next page near the bottom, one request at a time, '
      'with a skeleton footer, until the end', (tester) async {
    final gate = Completer<void>();
    final rig = await _pump(
      tester,
      transactionsHandler: _pages(
        () => 35,
        _transaction,
        answer: (page) async {
          if (page == 2) await gate.future;
          return null;
        },
      ),
    );
    // Page 1 alone does not reach the bottom zone.
    expect(rig.transactionPages, [1]);
    expect(find.text('Load more'), findsNothing);

    // Rapid drags while page 2 is held back: one request only.
    await rig.drag();
    expect(rig.transactionPages, [1, 2]);
    expect(rig.loaded.transactions.loadingMore, isTrue);
    expect(find.byType(PageSkeleton), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    await rig.drag(10);
    expect(rig.transactionPages, [1, 2, 3, 4]);
    final ids = [for (final t in rig.loaded.transactions.items) t.id];
    expect(ids, hasLength(35));
    expect(ids.toSet(), hasLength(35));
    expect(rig.loaded.transactions.hasMore, isFalse);

    // The end: no more requests however long the member keeps dragging.
    await rig.drag();
    expect(rig.transactionPages, [1, 2, 3, 4]);
    expect(find.byType(PageSkeleton), findsNothing);
  });

  testWidgets('a failed page shows the reason and Try again appends it', (
    tester,
  ) async {
    var fail = true;
    final rig = await _pump(
      tester,
      transactionsHandler: _pages(
        () => 25,
        _transaction,
        answer: (page) async => page == 2 && fail
            ? FakeResponse.json(500, {'message': 'Later.'})
            : null,
      ),
    );
    await rig.drag();
    expect(find.text('Later.'), findsOneWidget);
    expect(find.text(_en.discoveryListTryAgain), findsOneWidget);
    expect(rig.loaded.transactions.items, hasLength(10));
    // A failure pauses loading: more dragging asks for nothing.
    await rig.drag();
    expect(rig.transactionPages, [1, 2]);

    fail = false;
    await tester.ensureVisible(find.text(_en.discoveryListTryAgain));
    await tester.tap(find.text(_en.discoveryListTryAgain));
    await tester.pumpAndSettle();
    expect(rig.loaded.transactions.items, hasLength(20));
    expect(find.text('Later.'), findsNothing);
  });

  testWidgets('a short first page keeps loading until the zone is left', (
    tester,
  ) async {
    final rig = await _pump(
      tester,
      transactionsHandler: (request) async {
        final page = int.parse(request.uri.queryParameters['page'] ?? '1');
        return FakeResponse.json(200, {
          'data': {
            'data': [for (var i = 0; i < 3; i++) _transaction(page * 10 + i)],
            'current_page': page,
            'last_page': 40,
          },
        });
      },
      tall: true,
    );
    expect(rig.transactionPages.length, greaterThan(2));
    final ids = [for (final t in rig.loaded.transactions.items) t.id];
    expect(ids.toSet(), hasLength(ids.length));
    expect(rig.transactionPages, [
      for (var i = 1; i <= rig.transactionPages.length; i++) i,
    ]);
  });

  testWidgets('empty activity shows the empty state and no requests follow', (
    tester,
  ) async {
    final rig = await _pump(tester, transactions: 0, tall: true);
    await rig.drag(1);
    expect(find.text(_en.earningsActivityEmptyTitle), findsOneWidget);
    await rig.drag();
    expect(rig.transactionPages, [1]);
  });

  testWidgets('the withdrawals tab loads lazily, once, and pages on its own', (
    tester,
  ) async {
    final gate = Completer<void>();
    final rig = await _pump(
      tester,
      withdrawalsHandler: _pages(
        () => 25,
        (id) => withdrawalJson(id, '$id.00', 'completed'),
        answer: (page) async {
          if (page == 2) await gate.future;
          return null;
        },
      ),
    );
    expect(rig.withdrawalPages, isEmpty);
    expect(rig.loaded.withdrawals.status, EarningsListStatus.idle);

    await rig.openWithdrawals();
    expect(find.byType(WithdrawalTile), findsWidgets);
    expect(find.byType(EarningsTransactionTile), findsNothing);
    // Scrolling down to the tabs may prefetch activity pages; from here on
    // the withdrawals tab pages on its own and asks for no activity page.
    final activityPages = List.of(rig.transactionPages);
    final activityItems = rig.loaded.transactions.items.length;

    // The tab opens at the tab switch, near the end of its first page, so
    // page 2 follows at once; it is held back, one request, no more.
    await rig.drag();
    expect(rig.withdrawalPages, [1, 2]);
    expect(rig.transactionPages, activityPages);
    expect(find.byType(PageSkeleton), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    await rig.drag();
    expect(rig.withdrawalPages, [1, 2, 3]);
    expect(rig.loaded.withdrawals.items, hasLength(25));
    expect(rig.loaded.withdrawals.hasMore, isFalse);

    // Back and forth keeps both lists and asks for nothing again.
    await rig.openActivity();
    expect(find.byType(EarningsTransactionTile), findsWidgets);
    expect(rig.loaded.transactions.items, hasLength(activityItems));
    await rig.openWithdrawals();
    expect(rig.loaded.withdrawals.items, hasLength(25));
    expect(rig.withdrawalPages, [1, 2, 3]);
    expect(rig.transactionPages, activityPages);
  });

  testWidgets('an empty withdrawals tab shows the empty state', (tester) async {
    final rig = await _pump(tester, withdrawals: 0);
    await rig.openWithdrawals();
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(_en.earningsWithdrawalsEmptyTitle), findsOneWidget);
    expect(find.text(_en.earningsWithdrawalsEmptyMessage), findsOneWidget);
    expect(rig.withdrawalPages, [1]);
  });

  testWidgets('a failed first withdrawals page offers a retry', (tester) async {
    var fail = true;
    final rig = await _pump(
      tester,
      withdrawalsHandler: _pages(
        () => 5,
        (id) => withdrawalJson(id, '$id.00', 'completed'),
        answer: (page) async =>
            fail ? FakeResponse.json(500, {'message': 'Nope.'}) : null,
      ),
    );
    await rig.openWithdrawals();
    expect(find.text('Nope.'), findsOneWidget);
    fail = false;
    await tester.ensureVisible(find.text(_en.commonActionRetry));
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(rig.loaded.withdrawals.items, hasLength(5));
    expect(find.text('Nope.'), findsNothing);
  });

  testWidgets('realtime merges the newest page and keeps the loaded rows', (
    tester,
  ) async {
    var transactions = 25;
    var withdrawals = 25;
    final rig = await _pump(
      tester,
      transactionCount: () => transactions,
      withdrawalCount: () => withdrawals,
    );
    await rig.openWithdrawals();
    await rig.drag();
    await rig.openActivity();
    await rig.drag(8);
    expect(rig.loaded.transactions.items, hasLength(25));
    expect(rig.loaded.withdrawals.items, hasLength(25));
    final before = [...rig.transactionPages];

    transactions = 26;
    withdrawals = 26;
    rig.rig.kit.pushUpdate(['earnings']);
    await letRealtimeArriveUntil(
      tester,
      () => rig.loaded.transactions.items.length == 26,
    );
    await letRealtimeArriveUntil(
      tester,
      () => rig.loaded.withdrawals.items.length == 26,
    );
    final tx = [for (final t in rig.loaded.transactions.items) t.id];
    expect(tx.first, 't26');
    expect(tx.toSet(), hasLength(26));
    expect([for (final w in rig.loaded.withdrawals.items) w.id].first, 26);
    // Only page 1 of each list was asked for, not the whole page again.
    expect(rig.transactionPages.skip(before.length), [1]);
    expect(rig.withdrawalPages.last, 1);
  });

  testWidgets('pull to refresh starts the lists over from page 1', (
    tester,
  ) async {
    final rig = await _pump(tester);
    await rig.openWithdrawals();
    await rig.openActivity();
    await rig.drag();
    expect(rig.loaded.transactions.items.length, greaterThan(10));

    final done = Completer<void>();
    rig.bloc.add(EarningsRefreshRequested(done: done));
    for (var i = 0; i < 100 && !done.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(done.isCompleted, isTrue);
    await tester.pumpAndSettle();
    // Page 1 was asked for again on each list; the member's scroll position
    // may then load page 2 again, but the rows are unique and in order.
    expect(rig.transactionPages.where((p) => p == 1), hasLength(2));
    expect(rig.withdrawalPages.where((p) => p == 1), hasLength(2));
    expect(rig.loaded.withdrawals.status, EarningsListStatus.ready);
    final ids = [for (final t in rig.loaded.transactions.items) t.id];
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids.first, 't35');
  });

  testWidgets('pull to refresh keeps the withdrawals on screen until the '
      'fresh page lands', (tester) async {
    var count = 15;
    Completer<void>? gate;
    final rig = await _pump(
      tester,
      withdrawalsHandler: _pages(
        () => count,
        (id) => withdrawalJson(id, '$id.00', 'completed'),
        answer: (page) async {
          await gate?.future;
          return null;
        },
      ),
    );
    await rig.openWithdrawals();
    expect(rig.loaded.withdrawals.status, EarningsListStatus.ready);
    expect(find.byType(WithdrawalTile), findsWidgets);

    gate = Completer<void>();
    count = 16;
    final done = Completer<void>();
    rig.bloc.add(EarningsRefreshRequested(done: done));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // The response is held back: the rows stay, no skeleton, no loading.
    expect(done.isCompleted, isFalse);
    expect(rig.loaded.withdrawals.status, EarningsListStatus.ready);
    expect(rig.loaded.withdrawals.items, isNotEmpty);
    expect(find.byType(WithdrawalTile), findsWidgets);
    expect(find.byType(PageSkeleton), findsNothing);

    gate.complete();
    for (var i = 0; i < 100 && !done.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(rig.loaded.withdrawals.status, EarningsListStatus.ready);
    expect(rig.loaded.withdrawals.items.first.id, 16);
  });

  testWidgets('a newer realtime merge is not overwritten by an older '
      'pull-to-refresh answer', (tester) async {
    var count = 15;
    var holdNext = false;
    final held = Completer<void>();
    var heldStarted = false;
    final rig = await _pump(
      tester,
      withdrawalsHandler: (request) async {
        final page = int.parse(request.uri.queryParameters['page'] ?? '1');
        final snapshot = count;
        if (holdNext) {
          holdNext = false;
          heldStarted = true;
          await held.future;
        }
        final ids = [for (var id = snapshot; id >= 1; id--) id];
        return FakeResponse.json(200, {
          'data': {
            'data': [
              for (final id in ids.skip((page - 1) * 10).take(10))
                withdrawalJson(id, '$id.00', 'completed'),
            ],
            'current_page': page,
            'last_page': (snapshot / 10).ceil(),
          },
        });
      },
    );
    await rig.openWithdrawals();
    expect(rig.loaded.withdrawals.items.first.id, 15);

    // The refresh asks for page 1 and is held back with the old data.
    holdNext = true;
    final done = Completer<void>();
    rig.bloc.add(EarningsRefreshRequested(done: done));
    for (var i = 0; i < 40 && !heldStarted; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(heldStarted, isTrue);

    // A realtime merge started later brings a newer row, and finishes first.
    count = 16;
    rig.rig.kit.pushUpdate(['earnings']);
    await letRealtimeArriveUntil(
      tester,
      () => rig.loaded.withdrawals.items.first.id == 16,
    );
    expect(rig.loaded.withdrawals.items.first.id, 16);

    // The old refresh answer lands: the newer row stays.
    held.complete();
    for (var i = 0; i < 100 && !done.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(done.isCompleted, isTrue);
    expect(rig.loaded.withdrawals.items.first.id, 16);
  });
}
