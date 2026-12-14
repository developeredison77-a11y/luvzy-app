import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_order.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/coin_package.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/paged_result.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/payments_info.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/entities/wallet_transaction.dart';
import 'package:luvzy_app/modules/wallet/domain/repositories/wallet_repository.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_coin_packages.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_orders.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_transactions.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_bloc.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_event.dart';
import 'package:luvzy_app/modules/wallet/wallet/presentation/bloc/wallet_state.dart';

const page = PageInfo(currentPage: 1, lastPage: 1);
WalletSummary summary(int balance) => WalletSummary(
  balance: balance,
  payments: const PaymentsInfo(enabled: false),
);

class _Calls implements CallRepository {
  final events = StreamController<CallActivity>.broadcast();
  @override
  Stream<CallActivity> watchActivity() => events.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected call request');
}

class _Wallet implements WalletRepository {
  final updates = StreamController<void>.broadcast();
  Completer<WalletSummary>? pending;
  int balance = 50;
  int reads = 0;
  @override
  Future<WalletSummary> wallet() {
    reads++;
    return pending?.future ?? Future.value(summary(balance));
  }

  @override
  Future<List<CoinPackage>> packages() async => [];
  @override
  Future<PagedResult<WalletTransaction>> transactions({
    int page = 1,
    int perPage = 20,
  }) async => const PagedResult(items: [], page: pageInfo);
  @override
  Future<PagedResult<CoinOrder>> orders({
    int page = 1,
    int perPage = 20,
  }) async => const PagedResult(items: [], page: pageInfo);
  @override
  Stream<void> watchChanges() => updates.stream;
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected wallet request');
}

const pageInfo = PageInfo(currentPage: 1, lastPage: 1);

void main() {
  ledgerTests();
  packageRefreshTests();
  test(
    'call balance is retained when an older wallet refresh finishes later',
    () async {
      final repo = _Wallet();
      final calls = _Calls();
      final bloc = WalletBloc(
        getSummary: GetWalletSummary(repo),
        getPackages: GetCoinPackages(repo),
        getTransactions: GetWalletTransactions(repo),
        getOrders: GetWalletOrders(repo),
        watchChanges: WatchWalletChanges(repo),
        watchCallActivity: WatchCallActivity(calls),
      );
      addTearDown(() async {
        await bloc.close();
        await repo.updates.close();
        await calls.events.close();
      });
      final loaded = bloc.stream.firstWhere(
        (s) => s is WalletReady && s.summary is SectionLoaded<WalletSummary>,
      );
      bloc.add(const WalletStarted());
      await loaded;
      repo.pending = Completer<WalletSummary>();
      final refreshed = Completer<void>();
      bloc.add(WalletRefreshRequested(done: refreshed));
      while (repo.reads < 2) {
        await Future<void>.delayed(Duration.zero);
      }
      final applied = bloc.stream.firstWhere(
        (s) =>
            s is WalletReady &&
            s.summary is SectionLoaded<WalletSummary> &&
            (s.summary as SectionLoaded<WalletSummary>).data.balance == 10,
      );
      calls.events.add(const CallBalanceReported(10));
      await applied;
      repo.pending!.complete(summary(50));
      await refreshed.future;
      expect(
        ((bloc.state as WalletReady).summary as SectionLoaded<WalletSummary>)
            .data
            .balance,
        10,
      );
    },
  );
}

/// A ledger the test can change between reads: 3 pages of 2 rows, ids
/// descending from [top].
class _Ledger extends _Wallet {
  int top = 6;
  final asked = <int>[];
  final ordersAsked = <int>[];

  PagedResult<WalletTransaction> _page(int page) => PagedResult(
    items: [
      for (var i = 0; i < 2; i++)
        WalletTransaction(
          id: '${top - (page - 1) * 2 - i}',
          direction: 'credit',
          coins: 1,
          balanceAfter: 1,
          type: 'purchase',
          description: 'Entry',
        ),
    ],
    page: PageInfo(currentPage: page, lastPage: 3),
  );

  @override
  Future<PagedResult<WalletTransaction>> transactions({
    int page = 1,
    int perPage = 20,
  }) async {
    asked.add(page);
    return _page(page);
  }

  @override
  Future<PagedResult<CoinOrder>> orders({
    int page = 1,
    int perPage = 20,
  }) async {
    ordersAsked.add(page);
    return const PagedResult(items: [], page: pageInfo);
  }
}

WalletBloc _bloc(_Wallet repo, _Calls calls) => WalletBloc(
  getSummary: GetWalletSummary(repo),
  getPackages: GetCoinPackages(repo),
  getTransactions: GetWalletTransactions(repo),
  getOrders: GetWalletOrders(repo),
  watchChanges: WatchWalletChanges(repo),
  watchCallActivity: WatchCallActivity(calls),
);

List<String> _ids(WalletBloc bloc) => [
  for (final t in (bloc.state as WalletReady).transactions.items) t.id,
];

void ledgerTests() {
  test(
    'a realtime refresh keeps the pages already loaded and loses no row',
    () async {
      final repo = _Ledger();
      final calls = _Calls();
      final bloc = _bloc(repo, calls);
      addTearDown(() async {
        await bloc.close();
        await repo.updates.close();
        await calls.events.close();
      });
      bloc.add(const WalletStarted());
      await bloc.stream.firstWhere(
        (s) => s is WalletReady && !s.transactions.loading,
      );
      bloc.add(const WalletMoreTransactionsRequested());
      await bloc.stream.firstWhere(
        (s) => s is WalletReady && s.transactions.items.length == 4,
      );
      expect(repo.asked, [1, 2], reason: 'one request per page');
      expect(repo.ordersAsked, isEmpty, reason: 'Orders waits for its tab');

      repo.top = 7;
      repo.updates.add(null);
      await bloc.stream.firstWhere(
        (s) => s is WalletReady && s.transactions.items.length == 5,
      );
      expect(_ids(bloc), ['7', '6', '5', '4', '3']);
      expect(repo.asked, [1, 2, 1]);
      expect(
        (bloc.state as WalletReady).transactions.hasMore,
        isTrue,
        reason: 'page 3 is still to come',
      );
    },
  );

  test('Orders asks for its first page once, on the first open', () async {
    final repo = _Ledger();
    final calls = _Calls();
    final bloc = _bloc(repo, calls);
    addTearDown(() async {
      await bloc.close();
      await repo.updates.close();
      await calls.events.close();
    });
    bloc.add(const WalletStarted());
    await bloc.stream.firstWhere(
      (s) => s is WalletReady && !s.transactions.loading,
    );
    expect((bloc.state as WalletReady).orders.loading, isTrue);
    bloc.add(const WalletOrdersOpened());
    bloc.add(const WalletOrdersOpened());
    await bloc.stream.firstWhere((s) => s is WalletReady && s.orders.isEmpty);
    expect(repo.ordersAsked, [1]);
  });
}

CoinPackage _pack(int id, String code) => CoinPackage(
  id: id,
  code: code,
  name: code,
  coins: 100,
  bonusCoins: 0,
  totalCoins: 100,
  priceMinor: 900,
  currency: 'INR',
);

/// Packages the test can change or make fail between reads.
class _Packs extends _Wallet {
  List<CoinPackage> list = [_pack(1, 'welcome'), _pack(2, 'spark-plus')];
  bool fail = false;
  int packageReads = 0;
  @override
  Future<List<CoinPackage>> packages() async {
    packageReads++;
    if (fail) throw const Failure(FailureKind.network);
    return list;
  }
}

List<String> _codes(WalletState state) => switch (state) {
  WalletReady(packages: SectionLoaded(:final data)) => [
    for (final p in data) p.code,
  ],
  _ => const [],
};

void packageRefreshTests() {
  Future<(WalletBloc, _Packs)> started() async {
    final repo = _Packs();
    final calls = _Calls();
    final bloc = WalletBloc(
      getSummary: GetWalletSummary(repo),
      getPackages: GetCoinPackages(repo),
      getTransactions: GetWalletTransactions(repo),
      getOrders: GetWalletOrders(repo),
      watchChanges: WatchWalletChanges(repo),
      watchCallActivity: WatchCallActivity(calls),
    );
    addTearDown(() async {
      await bloc.close();
      await repo.updates.close();
      await calls.events.close();
    });
    final loaded = bloc.stream.firstWhere((s) => _codes(s).length == 2);
    bloc.add(const WalletStarted());
    await loaded;
    return (bloc, repo);
  }

  test('a realtime wallet change reloads the packages: the Welcome plan '
      'disappears after a first purchase made elsewhere', () async {
    final (bloc, repo) = await started();
    repo.list = [_pack(2, 'spark-plus')];
    final reloaded = bloc.stream.firstWhere((s) => _codes(s).length == 1);
    repo.updates.add(null);
    await reloaded;
    expect(_codes(bloc.state), ['spark-plus']);
  });

  test('a failed background package reload keeps the shown packages', () async {
    final (bloc, repo) = await started();
    repo.fail = true;
    final done = Completer<void>();
    bloc.add(WalletRefreshRequested(includePackages: true, done: done));
    await done.future;
    expect(repo.packageReads, 2);
    expect(_codes(bloc.state), ['welcome', 'spark-plus']);
  });
}
