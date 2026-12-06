import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';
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
/// activity and withdrawal requests (all the server's numbers).
class EarningsBloc extends Bloc<EarningsEvent, EarningsState> {
  EarningsBloc({
    required GetEarningsOverview getOverview,
    required GetEarningsStatistics getStatistics,
    required GetEarningsChart getChart,
    required GetWithdrawalEligibility getEligibility,
    required GetPayoutAccount getPayoutAccount,
    required GetEarningsTransactions getTransactions,
    required GetWithdrawals getWithdrawals,
    required WatchEarningsChanges watchChanges,
  }) : _getOverview = getOverview,
       _getStatistics = getStatistics,
       _getChart = getChart,
       _getEligibility = getEligibility,
       _getPayoutAccount = getPayoutAccount,
       _getTransactions = getTransactions,
       _getWithdrawals = getWithdrawals,
       _watchChanges = watchChanges,
       super(const EarningsInitial()) {
    on<EarningsStarted>(_onStarted);
    on<EarningsRetried>((event, emit) => _load(emit, showLoading: true));
    on<EarningsRefreshRequested>(_onRefresh);
    on<EarningsChartPeriodChanged>(_onChartPeriod);
    on<EarningsMoreTransactionsRequested>(_onMoreTransactions);
    on<EarningsMoreWithdrawalsRequested>(_onMoreWithdrawals);
  }

  final GetEarningsOverview _getOverview;
  final GetEarningsStatistics _getStatistics;
  final GetEarningsChart _getChart;
  final GetWithdrawalEligibility _getEligibility;
  final GetPayoutAccount _getPayoutAccount;
  final GetEarningsTransactions _getTransactions;
  final GetWithdrawals _getWithdrawals;
  final WatchEarningsChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;
  int _chartGeneration = 0;
  String _period = EarningsChartPeriod.week;

  Future<void> _onStarted(
    EarningsStarted event,
    Emitter<EarningsState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const EarningsRefreshRequested()),
    );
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

  Future<void> _load(
    Emitter<EarningsState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const EarningsLoading());
    try {
      // The overview first: it is the call that tells a non-host (403).
      final overview = await _getOverview();
      final rest = await Future.wait<Object?>([
        _getStatistics(),
        _getChart(period: _period),
        _getEligibility(),
        _getPayoutAccount(),
        _getTransactions(),
        _getWithdrawals(),
      ]);
      if (generation != _generation || isClosed) return;
      emit(
        EarningsLoaded(
          data: EarningsData(
            overview: overview,
            statistics: rest[0]! as EarningsStatistics,
            chart: rest[1]! as EarningsChart,
            eligibility: rest[2]! as WithdrawalEligibility,
            payout: rest[3] as PayoutAccount?,
            chartPeriod: _period,
          ),
          transactions: rest[4]! as PagedResult<EarningsTransaction>,
          withdrawals: rest[5]! as PagedResult<WithdrawalRecord>,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      // A failed background refresh keeps what is on screen.
      if (state is! EarningsLoaded) emit(EarningsFailure(failure));
    }
  }

  Future<void> _onChartPeriod(
    EarningsChartPeriodChanged event,
    Emitter<EarningsState> emit,
  ) async {
    final current = state;
    if (current is! EarningsLoaded ||
        !EarningsChartPeriod.all.contains(event.period) ||
        event.period == _period) {
      return;
    }
    final previous = _period;
    _period = event.period;
    final generation = ++_chartGeneration;
    try {
      final chart = await _getChart(period: event.period);
      if (generation != _chartGeneration || isClosed) return;
      final latest = _loaded(current);
      final data = latest.data;
      emit(
        EarningsLoaded(
          data: EarningsData(
            overview: data.overview,
            statistics: data.statistics,
            chart: chart,
            eligibility: data.eligibility,
            payout: data.payout,
            chartPeriod: event.period,
          ),
          transactions: latest.transactions,
          withdrawals: latest.withdrawals,
          loadingMoreTransactions: latest.loadingMoreTransactions,
          loadingMoreWithdrawals: latest.loadingMoreWithdrawals,
          transactionsFailure: latest.transactionsFailure,
          withdrawalsFailure: latest.withdrawalsFailure,
        ),
      );
    } on Failure {
      // The chart on screen stays with its period.
      if (generation == _chartGeneration) _period = previous;
    }
  }

  Future<void> _onMoreTransactions(
    EarningsMoreTransactionsRequested event,
    Emitter<EarningsState> emit,
  ) async {
    final current = state;
    if (current is! EarningsLoaded ||
        current.loadingMoreTransactions ||
        !current.transactions.page.hasMore) {
      return;
    }
    emit(
      EarningsLoaded(
        data: current.data,
        transactions: current.transactions,
        withdrawals: current.withdrawals,
        loadingMoreTransactions: true,
        loadingMoreWithdrawals: current.loadingMoreWithdrawals,
        withdrawalsFailure: current.withdrawalsFailure,
      ),
    );
    try {
      final page = await _getTransactions(
        page: current.transactions.page.currentPage + 1,
      );
      final latest = _loaded(current);
      emit(
        EarningsLoaded(
          data: latest.data,
          transactions: PagedResult(
            items: [...latest.transactions.items, ...page.items],
            page: page.page,
          ),
          withdrawals: latest.withdrawals,
          loadingMoreWithdrawals: latest.loadingMoreWithdrawals,
          withdrawalsFailure: latest.withdrawalsFailure,
        ),
      );
    } on Failure catch (failure) {
      final latest = _loaded(current);
      emit(
        EarningsLoaded(
          data: latest.data,
          transactions: latest.transactions,
          withdrawals: latest.withdrawals,
          loadingMoreWithdrawals: latest.loadingMoreWithdrawals,
          transactionsFailure: failure,
          withdrawalsFailure: latest.withdrawalsFailure,
        ),
      );
    }
  }

  Future<void> _onMoreWithdrawals(
    EarningsMoreWithdrawalsRequested event,
    Emitter<EarningsState> emit,
  ) async {
    final current = state;
    if (current is! EarningsLoaded ||
        current.loadingMoreWithdrawals ||
        !current.withdrawals.page.hasMore) {
      return;
    }
    emit(
      EarningsLoaded(
        data: current.data,
        transactions: current.transactions,
        withdrawals: current.withdrawals,
        loadingMoreTransactions: current.loadingMoreTransactions,
        loadingMoreWithdrawals: true,
        transactionsFailure: current.transactionsFailure,
      ),
    );
    try {
      final page = await _getWithdrawals(
        page: current.withdrawals.page.currentPage + 1,
      );
      final latest = _loaded(current);
      emit(
        EarningsLoaded(
          data: latest.data,
          transactions: latest.transactions,
          withdrawals: PagedResult(
            items: [...latest.withdrawals.items, ...page.items],
            page: page.page,
          ),
          loadingMoreTransactions: latest.loadingMoreTransactions,
          transactionsFailure: latest.transactionsFailure,
        ),
      );
    } on Failure catch (failure) {
      final latest = _loaded(current);
      emit(
        EarningsLoaded(
          data: latest.data,
          transactions: latest.transactions,
          withdrawals: latest.withdrawals,
          loadingMoreTransactions: latest.loadingMoreTransactions,
          transactionsFailure: latest.transactionsFailure,
          withdrawalsFailure: failure,
        ),
      );
    }
  }

  /// The loaded state now, or [fallback] when a reload replaced it.
  EarningsLoaded _loaded(EarningsLoaded fallback) {
    final current = state;
    return current is EarningsLoaded ? current : fallback;
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
