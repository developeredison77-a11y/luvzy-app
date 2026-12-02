import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../calls/domain/entities/call_activity.dart';
import '../../../../calls/domain/usecases/watch_call_activity.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/wallet_summary.dart';
import '../../../domain/entities/wallet_transaction.dart';
import '../../../domain/usecases/get_coin_packages.dart';
import '../../../domain/usecases/get_wallet_orders.dart';
import '../../../domain/usecases/get_wallet_summary.dart';
import '../../../domain/usecases/get_wallet_transactions.dart';
import '../../../domain/usecases/watch_wallet_changes.dart';
import 'wallet_event.dart';
import 'wallet_state.dart';

/// The wallet page: server balance, coin packs, coin ledger and coin
/// purchase history. Follows realtime `wallet`/`calls` and the call
/// activity (balance reports, finished calls).
class WalletBloc extends Bloc<WalletEvent, WalletState> {
  WalletBloc({
    required GetWalletSummary getSummary,
    required GetCoinPackages getPackages,
    required GetWalletTransactions getTransactions,
    required GetWalletOrders getOrders,
    required WatchWalletChanges watchChanges,
    required WatchCallActivity watchCallActivity,
  }) : _getSummary = getSummary,
       _getPackages = getPackages,
       _getTransactions = getTransactions,
       _getOrders = getOrders,
       _watchChanges = watchChanges,
       _watchCallActivity = watchCallActivity,
       super(const WalletInitial()) {
    on<WalletStarted>(_onStarted);
    on<WalletSummaryRetried>((event, emit) => _loadSummary(emit, retry: true));
    on<WalletPackagesRetried>((event, emit) => _loadPackages(emit));
    on<WalletTransactionsRetried>((event, emit) => _loadTransactions(emit));
    on<WalletOrdersRetried>((event, emit) => _loadOrders(emit));
    on<WalletRefreshRequested>(_onRefresh);
    on<WalletBalanceApplied>(_onBalanceApplied);
    on<WalletMoreTransactionsRequested>(_onMoreTransactions);
    on<WalletMoreOrdersRequested>(_onMoreOrders);
  }

  final GetWalletSummary _getSummary;
  final GetCoinPackages _getPackages;
  final GetWalletTransactions _getTransactions;
  final GetWalletOrders _getOrders;
  final WatchWalletChanges _watchChanges;
  final WatchCallActivity _watchCallActivity;
  StreamSubscription<void>? _changes;
  StreamSubscription<CallActivity>? _calls;
  int _summaryGeneration = 0;

  WalletReady get _ready {
    final current = state;
    return current is WalletReady ? current : const WalletReady.loading();
  }

  Future<void> _onStarted(
    WalletStarted event,
    Emitter<WalletState> emit,
  ) async {
    await _changes?.cancel();
    await _calls?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const WalletRefreshRequested()),
    );
    _calls = _watchCallActivity().listen((activity) {
      switch (activity) {
        case CallBalanceReported(:final balance):
          add(WalletBalanceApplied(balance));
        case CallFinished():
          add(const WalletRefreshRequested());
        case IncomingRingEnded() || IncomingListeningResumed():
          break;
      }
    });
    emit(const WalletReady.loading());
    await Future.wait([
      _loadSummary(emit),
      _loadPackages(emit),
      _loadTransactions(emit),
      _loadOrders(emit),
    ]);
  }

  Future<void> _onRefresh(
    WalletRefreshRequested event,
    Emitter<WalletState> emit,
  ) async {
    try {
      if (state is! WalletReady) return;
      await Future.wait([
        if (event.includeSummary) _loadSummary(emit),
        if (event.includePackages) _loadPackages(emit),
        _loadTransactions(emit, background: true),
        _loadOrders(emit, background: true),
      ]);
    } finally {
      event.done?.complete();
    }
  }

  void _onBalanceApplied(
    WalletBalanceApplied event,
    Emitter<WalletState> emit,
  ) {
    final current = _ready;
    final summary = current.summary;
    if (summary is! SectionLoaded<WalletSummary>) return;
    // Ignore responses from wallet requests that started before this update.
    _summaryGeneration++;
    emit(
      WalletReady(
        summary: SectionLoaded(
          WalletSummary(
            balance: event.balance,
            payments: summary.data.payments,
          ),
        ),
        packages: current.packages,
        transactions: current.transactions,
        orders: current.orders,
      ),
    );
  }

  Future<void> _loadSummary(
    Emitter<WalletState> emit, {
    bool retry = false,
  }) async {
    final generation = ++_summaryGeneration;
    final before = _ready;
    if (retry) {
      emit(
        WalletReady(
          summary: const SectionLoading(),
          packages: before.packages,
          transactions: before.transactions,
          orders: before.orders,
        ),
      );
    }
    WalletSection<WalletSummary> next;
    try {
      next = SectionLoaded(await _getSummary());
    } on Failure catch (failure) {
      // A failed background refresh keeps the last known balance.
      final known = _ready.summary;
      next = known is SectionLoaded<WalletSummary>
          ? known
          : SectionFailed(failure);
    }
    if (isClosed || generation != _summaryGeneration) return;
    final current = _ready;
    emit(
      WalletReady(
        summary: next,
        packages: current.packages,
        transactions: current.transactions,
        orders: current.orders,
      ),
    );
  }

  Future<void> _loadPackages(Emitter<WalletState> emit) async {
    final before = _ready;
    if (before.packages is SectionFailed) {
      emit(
        WalletReady(
          summary: before.summary,
          packages: const SectionLoading(),
          transactions: before.transactions,
          orders: before.orders,
        ),
      );
    }
    WalletSection<List<CoinPackage>> next;
    try {
      next = SectionLoaded(await _getPackages());
    } on Failure catch (failure) {
      next = SectionFailed(failure);
    }
    if (isClosed) return;
    final current = _ready;
    emit(
      WalletReady(
        summary: current.summary,
        packages: next,
        transactions: current.transactions,
        orders: current.orders,
      ),
    );
  }

  Future<void> _loadTransactions(
    Emitter<WalletState> emit, {
    bool background = false,
  }) async {
    final before = _ready.transactions;
    if (!background || before.items.isEmpty) {
      _emitTransactions(emit, HistoryView(page: before.page, loading: true));
    }
    HistoryView<WalletTransaction> next;
    try {
      final page = await _getTransactions();
      next = HistoryView(items: page.items, page: page.page);
    } on Failure catch (failure) {
      final known = _ready.transactions;
      next = HistoryView(
        items: known.items,
        page: known.page,
        failure: known.items.isEmpty || !background ? failure : null,
      );
    }
    if (isClosed) return;
    _emitTransactions(emit, next);
  }

  Future<void> _loadOrders(
    Emitter<WalletState> emit, {
    bool background = false,
  }) async {
    final before = _ready.orders;
    if (!background || before.items.isEmpty) {
      _emitOrders(emit, HistoryView(page: before.page, loading: true));
    }
    HistoryView<CoinOrder> next;
    try {
      final page = await _getOrders();
      next = HistoryView(items: page.items, page: page.page);
    } on Failure catch (failure) {
      final known = _ready.orders;
      next = HistoryView(
        items: known.items,
        page: known.page,
        failure: known.items.isEmpty || !background ? failure : null,
      );
    }
    if (isClosed) return;
    _emitOrders(emit, next);
  }

  Future<void> _onMoreTransactions(
    WalletMoreTransactionsRequested event,
    Emitter<WalletState> emit,
  ) async {
    final history = _ready.transactions;
    if (history.loading || history.loadingMore || !history.hasMore) return;
    _emitTransactions(
      emit,
      HistoryView(items: history.items, page: history.page, loadingMore: true),
    );
    try {
      final PagedResult<WalletTransaction> page = await _getTransactions(
        page: history.page.currentPage + 1,
      );
      final seen = {for (final item in history.items) item.id};
      _emitTransactions(
        emit,
        HistoryView(
          items: [
            ...history.items,
            for (final item in page.items)
              if (!seen.contains(item.id)) item,
          ],
          page: page.page,
        ),
      );
    } on Failure catch (failure) {
      _emitTransactions(
        emit,
        HistoryView(items: history.items, page: history.page, failure: failure),
      );
    }
  }

  Future<void> _onMoreOrders(
    WalletMoreOrdersRequested event,
    Emitter<WalletState> emit,
  ) async {
    final history = _ready.orders;
    if (history.loading || history.loadingMore || !history.hasMore) return;
    _emitOrders(
      emit,
      HistoryView(items: history.items, page: history.page, loadingMore: true),
    );
    try {
      final PagedResult<CoinOrder> page = await _getOrders(
        page: history.page.currentPage + 1,
      );
      final seen = {for (final item in history.items) item.id};
      _emitOrders(
        emit,
        HistoryView(
          items: [
            ...history.items,
            for (final item in page.items)
              if (!seen.contains(item.id)) item,
          ],
          page: page.page,
        ),
      );
    } on Failure catch (failure) {
      _emitOrders(
        emit,
        HistoryView(items: history.items, page: history.page, failure: failure),
      );
    }
  }

  void _emitTransactions(
    Emitter<WalletState> emit,
    HistoryView<WalletTransaction> next,
  ) {
    final current = _ready;
    emit(
      WalletReady(
        summary: current.summary,
        packages: current.packages,
        transactions: next,
        orders: current.orders,
      ),
    );
  }

  void _emitOrders(Emitter<WalletState> emit, HistoryView<CoinOrder> next) {
    final current = _ready;
    emit(
      WalletReady(
        summary: current.summary,
        packages: current.packages,
        transactions: current.transactions,
        orders: next,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _calls?.cancel();
    return super.close();
  }
}
