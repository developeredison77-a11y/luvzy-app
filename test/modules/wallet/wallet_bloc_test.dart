import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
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
