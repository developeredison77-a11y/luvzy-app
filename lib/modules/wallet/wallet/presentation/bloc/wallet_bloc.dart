import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../../../../core/pagination/paginator.dart';
import '../../../../calls/domain/entities/call_activity.dart';
import '../../../../calls/domain/usecases/watch_call_activity.dart';
import '../../../domain/entities/coin_order.dart';
import '../../../domain/entities/coin_package.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/payments_info.dart';
import '../../../domain/entities/wallet_summary.dart';
import '../../../domain/entities/wallet_transaction.dart';
import '../../../domain/services/play_billing.dart';
import '../../../domain/services/play_recovery_coordinator.dart';
import '../../../domain/usecases/get_coin_packages.dart';
import '../../../domain/usecases/get_wallet_orders.dart';
import '../../../domain/usecases/get_wallet_summary.dart';
import '../../../domain/usecases/get_wallet_transactions.dart';
import '../../../domain/usecases/query_play_products.dart';
import '../../../domain/usecases/recover_play_purchases.dart'
    show PlayRecoverySummary;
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
    PlayRecoveryCoordinator? recovery,
    QueryPlayProducts? queryPlayProducts,
    String Function() platformName = clientPlatformName,
  }) : _recovery = recovery,
       _queryProducts = queryPlayProducts,
       _platformName = platformName,
       _getSummary = getSummary,
       _getPackages = getPackages,
       _getTransactions = getTransactions,
       _getOrders = getOrders,
       _watchChanges = watchChanges,
       _watchCallActivity = watchCallActivity,
       super(const WalletInitial()) {
    on<WalletStarted>(_onStarted);
    on<WalletSummaryRetried>((event, emit) => _loadSummary(emit, retry: true));
    on<WalletPackagesRetried>((event, emit) => _loadPackages(emit));
    on<WalletTransactionsRetried>((event, emit) => _loadFirst(_tx, emit));
    on<WalletOrdersRetried>((event, emit) => _loadFirst(_orders, emit));
    on<WalletOrdersOpened>(_onOrdersOpened);
    on<WalletRefreshRequested>(_onRefresh);
    on<WalletBalanceApplied>(_onBalanceApplied);
    on<WalletPlayPricesRequested>((event, emit) => _loadPlayProducts(emit));
    on<WalletPlayRecoveryRequested>(
      (event, emit) => _recovery?.request(force: event.force),
    );
    on<WalletPlayRecoveryFinished>(_onRecoveryFinished);
    on<WalletMoreTransactionsRequested>((event, emit) => _loadMore(_tx, emit));
    on<WalletMoreOrdersRequested>((event, emit) => _loadMore(_orders, emit));
    on<WalletMoreTransactionsRetried>(
      (event, emit) => _loadMore(_tx, emit, retry: true),
    );
    on<WalletMoreOrdersRetried>(
      (event, emit) => _loadMore(_orders, emit, retry: true),
    );
  }

  final GetWalletSummary _getSummary;
  final GetCoinPackages _getPackages;
  final GetWalletTransactions _getTransactions;
  final GetWalletOrders _getOrders;
  final WatchWalletChanges _watchChanges;
  final WatchCallActivity _watchCallActivity;
  final PlayRecoveryCoordinator? _recovery;
  final QueryPlayProducts? _queryProducts;
  final String Function() _platformName;

  StreamSubscription<void>? _changes;
  StreamSubscription<CallActivity>? _calls;
  StreamSubscription<PlayRecoverySummary>? _recoveryResults;

  /// The pending-purchase notice was shown and no run has since found the
  /// purchase settled, so later runs stay quiet.
  bool _pendingNoticed = false;
  Set<String> _queriedProductIds = const {};
  final _pendingNotices = StreamController<void>.broadcast();

  /// Fires (at most once per recovery run) when Play holds a purchase of
  /// this member that is still pending. A passive notice, never an error.
  Stream<void> get pendingNotices => _pendingNotices.stream;

  final _closedNotices = StreamController<void>.broadcast();

  /// Fires when a recovery run met a purchase the server refused because its
  /// order is closed. Recovery sends such a purchase once per app run, so the
  /// notice shows once for it.
  Stream<void> get closedNotices => _closedNotices.stream;

  final _liveRefusedNotices = StreamController<void>.broadcast();

  /// Like [closedNotices], for a live purchase a test server refused.
  Stream<void> get liveRefusedNotices => _liveRefusedNotices.stream;
  int _summaryGeneration = 0;

  /// Rows per page the server sends by default for both lists.
  static const _perPage = 20;

  late final _Feed<WalletTransaction, String> _tx =
      _Feed<WalletTransaction, String>(
        (page) => _getTransactions(page: page),
        (item) => item.id,
      );
  late final _Feed<CoinOrder, int> _orders = _Feed<CoinOrder, int>(
    (page) => _getOrders(page: page),
    (item) => item.id,
  );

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
    _recoveryResults ??= _recovery?.results.listen(
      (summary) => add(WalletPlayRecoveryFinished(summary)),
    );
    _changes = _watchChanges().listen(
      // A purchase credited elsewhere (another device, the website, a
      // late gateway confirmation) can remove the Welcome plan.
      (_) => add(const WalletRefreshRequested(includePackages: true)),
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
    // The Orders tab loads on its first open; one that was open stays loaded.
    final reloadOrders = _orders.started;
    _tx.restart();
    _orders.restart();
    emit(const WalletReady.loading());
    await Future.wait([
      _loadSummary(emit),
      _loadPackages(emit),
      _loadFirst(_tx, emit),
      if (reloadOrders) _loadFirst(_orders, emit),
    ]);
    if (isClosed || !_playActive) return;
    _recovery
      ?..start()
      ..request();
    await _loadPlayProducts(emit);
  }

  /// Play recovery and prices run only on Android, when the server sells
  /// through Play.
  bool get _playActive =>
      _platformName() == 'android' && (_payments?.playBillingEnabled ?? false);

  PaymentsInfo? get _payments {
    final summary = _ready.summary;
    return summary is SectionLoaded<WalletSummary>
        ? summary.data.payments
        : null;
  }

  void _onRecoveryFinished(
    WalletPlayRecoveryFinished event,
    Emitter<WalletState> emit,
  ) {
    final summary = event.summary;
    if (summary.closed > 0) _closedNotices.add(null);
    if (summary.liveRefused > 0) _liveRefusedNotices.add(null);
    if (summary.credited > 0) {
      add(const WalletRefreshRequested(includePackages: true));
    }
    if (summary.pending > 0) {
      if (!_pendingNoticed) {
        _pendingNoticed = true;
        _pendingNotices.add(null);
      }
    } else {
      _pendingNoticed = false;
    }
  }

  /// Asks Play for the prices of the packs' products. [onlyNew] asks only
  /// when a pack has a product that was not asked before.
  Future<void> _loadPlayProducts(
    Emitter<WalletState> emit, {
    bool onlyNew = false,
  }) async {
    final query = _queryProducts;
    final packages = _ready.packages;
    if (query == null ||
        !_playActive ||
        packages is! SectionLoaded<List<CoinPackage>>) {
      return;
    }
    final ids = {
      for (final pack in packages.data)
        if (pack.playProductId case final id? when id.isNotEmpty) id,
    };
    if (onlyNew && _queriedProductIds.containsAll(ids)) return;
    Map<String, PlayProduct>? products;
    try {
      products = await query(ids.toList());
    } on Exception {
      // Not known: no stale price, and no pack counts as unsold.
      products = null;
    }
    if (isClosed) return;
    _queriedProductIds = products == null ? const {} : ids;
    final current = _ready;
    emit(
      WalletReady(
        summary: current.summary,
        packages: current.packages,
        transactions: current.transactions,
        orders: current.orders,
        playProducts: products,
      ),
    );
  }

  Future<void> _onOrdersOpened(
    WalletOrdersOpened event,
    Emitter<WalletState> emit,
  ) async {
    if (_orders.started) return;
    await _loadFirst(_orders, emit);
  }

  Future<void> _onRefresh(
    WalletRefreshRequested event,
    Emitter<WalletState> emit,
  ) async {
    try {
      if (state is! WalletReady) return;
      await Future.wait([
        if (event.includeSummary) _loadSummary(emit),
        if (event.includePackages) _loadPackages(emit, background: true),
        _loadFirst(_tx, emit, background: true),
        if (_orders.started) _loadFirst(_orders, emit, background: true),
      ]);
      if (event.includePackages && !isClosed) {
        await _loadPlayProducts(emit, onlyNew: true);
      }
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
        playProducts: current.playProducts,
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
          playProducts: before.playProducts,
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
    if (next case SectionLoaded<WalletSummary>(:final data)) {
      _recovery?.configure(
        playBillingEnabled: data.payments.playBillingEnabled,
        playAccountId: data.payments.playAccountId,
      );
    }
    final current = _ready;
    emit(
      WalletReady(
        summary: next,
        packages: current.packages,
        transactions: current.transactions,
        orders: current.orders,
        playProducts: current.playProducts,
      ),
    );
  }

  /// [background] reloads keep the list on screen when the reload fails.
  Future<void> _loadPackages(
    Emitter<WalletState> emit, {
    bool background = false,
  }) async {
    final before = _ready;
    if (before.packages is SectionFailed) {
      emit(
        WalletReady(
          summary: before.summary,
          packages: const SectionLoading(),
          transactions: before.transactions,
          orders: before.orders,
          playProducts: before.playProducts,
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
    if (background &&
        next is SectionFailed &&
        current.packages is SectionLoaded) {
      return;
    }
    emit(
      WalletReady(
        summary: current.summary,
        packages: next,
        transactions: current.transactions,
        orders: current.orders,
        playProducts: current.playProducts,
      ),
    );
  }

  /// Loads page 1 of [feed]. A background load of a list that already has
  /// rows merges the fresh head into them and keeps what was scrolled in;
  /// every other load starts the list over.
  Future<void> _loadFirst<T, K>(
    _Feed<T, K> feed,
    Emitter<WalletState> emit, {
    bool background = false,
  }) async {
    final pager = feed.pager;
    if (background && !pager.isEmpty) {
      final request = pager.beginHead();
      try {
        final page = await feed.fetch(1);
        if (isClosed) return;
        if (pager.completeHead(request, page)) _emitFeeds(emit);
      } on Failure {
        // A failed background refresh keeps the rows as they are.
        if (!isClosed) pager.failHead(request);
      }
      return;
    }
    feed.started = true;
    final generation = pager.reset();
    feed.loadingFirst = true;
    feed.firstFailure = null;
    _emitFeeds(emit);
    try {
      final page = await feed.fetch(1);
      if (isClosed || !pager.applyFirst(generation, page)) return;
      feed.loadingFirst = false;
    } on Failure catch (failure) {
      if (isClosed || generation != pager.generation) return;
      feed.loadingFirst = false;
      feed.firstFailure = failure;
    }
    _emitFeeds(emit);
  }

  /// Loads the next page of [feed]: one request at a time, and none while a
  /// failure waits for its retry.
  Future<void> _loadMore<T, K>(
    _Feed<T, K> feed,
    Emitter<WalletState> emit, {
    bool retry = false,
  }) async {
    final pager = feed.pager;
    if (feed.loadingFirst) return;
    final request = pager.beginNext(retry: retry);
    if (request == null) return;
    _emitFeeds(emit);
    try {
      final page = await feed.fetch(request.page);
      if (isClosed) return;
      if (pager.completeNext(request, page)) _emitFeeds(emit);
    } on Failure catch (failure) {
      if (isClosed) return;
      if (pager.failNext(request, failure)) _emitFeeds(emit);
    }
  }

  void _emitFeeds(Emitter<WalletState> emit) {
    final current = _ready;
    emit(
      WalletReady(
        summary: current.summary,
        packages: current.packages,
        transactions: _tx.view(),
        orders: _orders.view(),
        playProducts: current.playProducts,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    await _calls?.cancel();
    await _recoveryResults?.cancel();
    await _pendingNotices.close();
    await _closedNotices.close();
    await _liveRefusedNotices.close();
    return super.close();
  }
}

/// One paged list of the page: its [Paginator], how to fetch a page and what
/// the first load is doing.
class _Feed<T, K> {
  _Feed(this.fetch, K Function(T item) keyOf)
    : pager = Paginator<T, K>(keyOf: keyOf, perPage: WalletBloc._perPage);

  final Future<PagedResult<T>> Function(int page) fetch;
  final Paginator<T, K> pager;

  /// The first page was asked for (the Orders tab asks on its first open).
  bool started = false;

  /// The first page is loading, or not asked for yet.
  bool loadingFirst = true;
  Failure? firstFailure;

  void restart() {
    pager.reset();
    started = false;
    loadingFirst = true;
    firstFailure = null;
  }

  HistoryView<T> view() => HistoryView<T>(
    items: pager.items,
    loading: loadingFirst,
    loadingMore: pager.loadingMore,
    hasMore: pager.hasMore,
    failure: firstFailure,
    moreFailure: pager.failure as Failure?,
  );
}
