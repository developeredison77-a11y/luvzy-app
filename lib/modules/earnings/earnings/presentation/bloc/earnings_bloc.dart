import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/pagination/paginator.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';
import '../../../domain/usecases/cancel_withdrawal.dart';
import '../../../domain/usecases/get_earnings_chart.dart';
import '../../../domain/usecases/get_earnings_overview.dart';
import '../../../domain/usecases/get_earnings_statistics.dart';
import '../../../domain/usecases/get_earnings_transactions.dart';
import '../../../domain/usecases/get_payout_account.dart';
import '../../../domain/usecases/get_withdrawal_eligibility.dart';
import '../../../domain/usecases/get_withdrawals.dart';
import '../../../domain/usecases/watch_earnings_changes.dart';
import 'earnings_event.dart';
import 'earnings_state.dart';

/// The host's earnings page: balances, summary, chart, payout account,
/// activity and withdrawal requests (all the server's numbers). The two
/// lists page independently; the withdrawals load when their tab first opens.
class EarningsBloc extends Bloc<EarningsEvent, EarningsState> {
  EarningsBloc({
    required GetEarningsOverview getOverview,
    required GetEarningsStatistics getStatistics,
    required GetEarningsChart getChart,
    required GetWithdrawalEligibility getEligibility,
    required GetPayoutAccount getPayoutAccount,
    required GetEarningsTransactions getTransactions,
    required GetWithdrawals getWithdrawals,
    required CancelWithdrawal cancelWithdrawal,
    required WatchEarningsChanges watchChanges,
  }) : _getOverview = getOverview,
       _getStatistics = getStatistics,
       _getChart = getChart,
       _getEligibility = getEligibility,
       _getPayoutAccount = getPayoutAccount,
       _getTransactions = getTransactions,
       _getWithdrawals = getWithdrawals,
       _cancelWithdrawal = cancelWithdrawal,
       _watchChanges = watchChanges,
       super(const EarningsInitial()) {
    on<EarningsStarted>(_onStarted);
    on<EarningsRetried>((event, emit) => _load(emit, showLoading: true));
    on<EarningsRefreshRequested>(_onRefresh);
    on<EarningsChanged>(_onChanged);
    on<EarningsMoreTransactionsRequested>(
      (event, emit) => _moreTransactions(emit, retry: false),
    );
    on<EarningsMoreTransactionsRetried>(
      (event, emit) => _moreTransactions(emit, retry: true),
    );
    on<EarningsWithdrawalsOpened>(_onWithdrawalsOpened);
    on<EarningsWithdrawalsRetried>((event, emit) => _startWithdrawals(emit));
    on<EarningsMoreWithdrawalsRequested>(
      (event, emit) => _moreWithdrawals(emit, retry: false),
    );
    on<EarningsMoreWithdrawalsRetried>(
      (event, emit) => _moreWithdrawals(emit, retry: true),
    );
    on<EarningsWithdrawalCancelRequested>(_onCancelRequested);
    on<EarningsCancelNoticeDismissed>(_onCancelNoticeDismissed);
  }

  /// The page size both lists ask for (the repository's default).
  static const _perPage = 10;

  final GetEarningsOverview _getOverview;
  final GetEarningsStatistics _getStatistics;
  final GetEarningsChart _getChart;
  final GetWithdrawalEligibility _getEligibility;
  final GetPayoutAccount _getPayoutAccount;
  final GetEarningsTransactions _getTransactions;
  final GetWithdrawals _getWithdrawals;
  final CancelWithdrawal _cancelWithdrawal;
  final WatchEarningsChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;
  int _summaryGeneration = 0;

  // Bumped whenever a refresh or a head merge of that list sends its request.
  // A refresh applies its page only if no later request was sent meanwhile,
  // so an older answer never overwrites newer rows.
  int _transactionsSeq = 0;
  int _withdrawalsSeq = 0;

  // The page model; every emit builds a new state from it. `_data` is null
  // until the first load succeeds, and again while a retry loads.
  EarningsData? _data;
  final Paginator<EarningsTransaction, String> _transactions = Paginator(
    keyOf: (item) => item.id,
    perPage: _perPage,
  );
  final Paginator<WithdrawalRecord, int> _withdrawals = Paginator(
    keyOf: (record) => record.id,
    perPage: _perPage,
  );
  EarningsListStatus _withdrawalsStatus = EarningsListStatus.idle;
  Failure? _withdrawalsFailure;
  int? _cancellingId;
  WithdrawalCancelNotice _cancelNotice = WithdrawalCancelNotice.idle;
  Failure? _cancelFailure;

  void _emitLoaded(Emitter<EarningsState> emit) {
    final data = _data;
    if (data == null || isClosed) return;
    emit(
      EarningsLoaded(
        data: data,
        transactions: _view(_transactions, EarningsListStatus.ready, null),
        withdrawals: _withdrawalsStatus == EarningsListStatus.idle
            ? const EarningsPagedList.idle()
            : _view(_withdrawals, _withdrawalsStatus, _withdrawalsFailure),
        cancellingId: _cancellingId,
        cancelNotice: _cancelNotice,
        cancelFailure: _cancelFailure,
      ),
    );
  }

  EarningsPagedList<T> _view<T, K>(
    Paginator<T, K> paginator,
    EarningsListStatus status,
    Failure? failure,
  ) {
    final error = paginator.failure;
    return EarningsPagedList<T>(
      status: status,
      items: paginator.items,
      hasMore: paginator.hasMore,
      loadingMore: paginator.loadingMore,
      failure: failure,
      moreFailure:
          paginator.failureKind == PaginationFailureKind.nextPage &&
              error is Failure
          ? error
          : null,
    );
  }

  Future<void> _onStarted(
    EarningsStarted event,
    Emitter<EarningsState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen((_) {
      if (!isClosed) add(const EarningsChanged());
    });
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    EarningsRefreshRequested event,
    Emitter<EarningsState> emit,
  ) async {
    try {
      await _load(emit, showLoading: state is! EarningsLoaded);
    } finally {
      event.done?.complete();
    }
  }

  /// Loads the summary and page 1 of the transactions, then starts both
  /// lists over. The rows on screen stay until the fresh ones arrive. The
  /// withdrawals reload only when their tab was opened before.
  Future<void> _load(
    Emitter<EarningsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) {
      _data = null;
      emit(const EarningsLoading());
    }
    // Withdrawals already on screen refresh in the background.
    final quietWithdrawals = _withdrawalsStatus == EarningsListStatus.ready;
    try {
      // The overview first: it is the call that tells a non-host (403).
      final overview = await _getOverview();
      final transactionsSeq = ++_transactionsSeq;
      final withdrawalsSeq = ++_withdrawalsSeq;
      final rest = await Future.wait<Object?>([
        _getStatistics(),
        _getChart(),
        _getEligibility(),
        _getPayoutAccount(),
        _getTransactions(),
        if (quietWithdrawals) _quietWithdrawals(),
      ]);
      if (generation != _generation || isClosed) return;
      _data = EarningsData(
        overview: overview,
        statistics: rest[0]! as EarningsStatistics,
        chart: rest[1]! as EarningsChart,
        eligibility: rest[2]! as WithdrawalEligibility,
        payout: rest[3] as PayoutAccount?,
      );
      if (transactionsSeq == _transactionsSeq) {
        _transactions.applyFirst(
          _transactions.reset(),
          rest[4]! as PagedResult<EarningsTransaction>,
        );
      }
      if (_withdrawalsStatus == EarningsListStatus.idle) {
        _withdrawals.reset();
        _emitLoaded(emit);
      } else if (quietWithdrawals) {
        // Swap in the fresh first page at once; a failed refresh keeps the
        // rows already shown.
        final fresh = rest[5] as PagedResult<WithdrawalRecord>?;
        if (fresh != null && withdrawalsSeq == _withdrawalsSeq) {
          _withdrawals.applyFirst(_withdrawals.reset(), fresh);
        }
        _emitLoaded(emit);
      } else {
        await _startWithdrawals(emit);
      }
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      // A failed background refresh keeps what is on screen.
      if (state is! EarningsLoaded) emit(EarningsFailure(failure));
    }
  }

  /// Page 1 of the withdrawals, or null when it failed (the caller keeps the
  /// rows it has).
  Future<PagedResult<WithdrawalRecord>?> _quietWithdrawals() async {
    try {
      return await _getWithdrawals();
    } on Failure {
      return null;
    }
  }

  /// Quietly refreshes the summary and merges the newest page into each
  /// loaded list, anchored: rows at the top are added or updated and the rows
  /// loaded below stay.
  Future<void> _onChanged(
    EarningsChanged event,
    Emitter<EarningsState> emit,
  ) async {
    if (_data == null) return;
    await Future.wait<void>([
      _refreshSummary(emit),
      _mergeTransactions(emit),
      _mergeWithdrawals(emit),
    ]);
  }

  Future<void> _refreshSummary(Emitter<EarningsState> emit) async {
    final generation = ++_summaryGeneration;
    try {
      final overview = await _getOverview();
      final rest = await Future.wait<Object?>([
        _getStatistics(),
        _getChart(),
        _getEligibility(),
        _getPayoutAccount(),
      ]);
      final current = _data;
      if (generation != _summaryGeneration || isClosed || current == null) {
        return;
      }
      _data = EarningsData(
        overview: overview,
        statistics: rest[0]! as EarningsStatistics,
        chart: rest[1]! as EarningsChart,
        eligibility: rest[2]! as WithdrawalEligibility,
        payout: rest[3] as PayoutAccount?,
      );
      _emitLoaded(emit);
    } on Failure {
      // What is on screen stays.
    }
  }

  Future<void> _mergeTransactions(Emitter<EarningsState> emit) async {
    _transactionsSeq++;
    final request = _transactions.beginHead();
    try {
      final page = await _getTransactions();
      if (!_transactions.completeHead(request, page)) return;
    } on Failure {
      _transactions.failHead(request);
      return;
    }
    _emitLoaded(emit);
  }

  Future<void> _mergeWithdrawals(Emitter<EarningsState> emit) async {
    if (_withdrawalsStatus != EarningsListStatus.ready) return;
    _withdrawalsSeq++;
    final request = _withdrawals.beginHead();
    try {
      final page = await _getWithdrawals();
      if (!_withdrawals.completeHead(request, page)) return;
    } on Failure {
      _withdrawals.failHead(request);
      return;
    }
    _emitLoaded(emit);
  }

  Future<void> _moreTransactions(
    Emitter<EarningsState> emit, {
    required bool retry,
  }) async {
    if (_data == null) return;
    final request = _transactions.beginNext(retry: retry);
    if (request == null) return;
    _emitLoaded(emit);
    try {
      final page = await _getTransactions(page: request.page);
      if (!_transactions.completeNext(request, page)) return;
    } on Failure catch (failure) {
      if (!_transactions.failNext(request, failure)) return;
    }
    _emitLoaded(emit);
  }

  Future<void> _onWithdrawalsOpened(
    EarningsWithdrawalsOpened event,
    Emitter<EarningsState> emit,
  ) async {
    if (_data == null || _withdrawalsStatus != EarningsListStatus.idle) return;
    await _startWithdrawals(emit);
  }

  /// Starts the withdrawals over from page 1; the tab shows skeleton rows
  /// until it arrives.
  Future<void> _startWithdrawals(Emitter<EarningsState> emit) async {
    final generation = _withdrawals.reset();
    _withdrawalsStatus = EarningsListStatus.loading;
    _withdrawalsFailure = null;
    _emitLoaded(emit);
    try {
      final page = await _getWithdrawals();
      if (!_withdrawals.applyFirst(generation, page)) return;
      _withdrawalsStatus = EarningsListStatus.ready;
    } on Failure catch (failure) {
      if (generation != _withdrawals.generation) return;
      _withdrawalsStatus = EarningsListStatus.failed;
      _withdrawalsFailure = failure;
    }
    _emitLoaded(emit);
  }

  Future<void> _moreWithdrawals(
    Emitter<EarningsState> emit, {
    required bool retry,
  }) async {
    if (_data == null || _withdrawalsStatus != EarningsListStatus.ready) return;
    final request = _withdrawals.beginNext(retry: retry);
    if (request == null) return;
    _emitLoaded(emit);
    try {
      final page = await _getWithdrawals(page: request.page);
      if (!_withdrawals.completeNext(request, page)) return;
    } on Failure catch (failure) {
      if (!_withdrawals.failNext(request, failure)) return;
    }
    _emitLoaded(emit);
  }

  /// Cancels a pending withdrawal, one request at a time. On success the row
  /// becomes the server's record and the balances are refreshed (the held
  /// amount is available again); on failure the row stays as it was.
  Future<void> _onCancelRequested(
    EarningsWithdrawalCancelRequested event,
    Emitter<EarningsState> emit,
  ) async {
    if (_data == null || _cancellingId != null) return;
    _cancellingId = event.id;
    _cancelNotice = WithdrawalCancelNotice.idle;
    _cancelFailure = null;
    _emitLoaded(emit);
    try {
      final record = await _cancelWithdrawal(event.id);
      _withdrawals.replace(event.id, record);
      _cancelNotice = WithdrawalCancelNotice.cancelled;
    } on Failure catch (failure) {
      _cancelNotice = WithdrawalCancelNotice.failed;
      _cancelFailure = failure;
    } finally {
      _cancellingId = null;
    }
    _emitLoaded(emit);
    if (isClosed) return;
    if (_cancelNotice == WithdrawalCancelNotice.cancelled) {
      await _refreshSummary(emit);
    } else if (_cancelFailure?.statusCode != null) {
      // The server answered (an admin may have reviewed it meanwhile): show
      // the request's real status and the current balances.
      await Future.wait<void>([_refreshSummary(emit), _mergeWithdrawals(emit)]);
    }
  }

  void _onCancelNoticeDismissed(
    EarningsCancelNoticeDismissed event,
    Emitter<EarningsState> emit,
  ) {
    if (_cancelNotice == WithdrawalCancelNotice.idle) return;
    _cancelNotice = WithdrawalCancelNotice.idle;
    _cancelFailure = null;
    _emitLoaded(emit);
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
