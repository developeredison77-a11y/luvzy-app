import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/customer_api.dart';
import '../../../../core/utils/uuid.dart';
import '../../../session/session_controller.dart';
import '../../data/earnings_models.dart';
import '../../data/earnings_repository.dart';

@immutable
class EarningsSnapshot {
  const EarningsSnapshot({
    required this.overview,
    required this.statistics,
    required this.chart,
    required this.eligibility,
    required this.payout,
    required this.transactions,
    required this.withdrawals,
    this.loadingMoreTransactions = false,
    this.loadingMoreWithdrawals = false,
  });
  final EarningsOverview overview;
  final EarningsStatistics statistics;
  final EarningsChart chart;
  final WithdrawalEligibility eligibility;
  final PayoutAccount? payout;
  final PagedList<EarningsTransaction> transactions;
  final PagedList<WithdrawalRecord> withdrawals;
  final bool loadingMoreTransactions;
  final bool loadingMoreWithdrawals;

  EarningsSnapshot copyWith({
    EarningsOverview? overview,
    WithdrawalEligibility? eligibility,
    Object? payout = _keep,
    PagedList<EarningsTransaction>? transactions,
    PagedList<WithdrawalRecord>? withdrawals,
    bool? loadingMoreTransactions,
    bool? loadingMoreWithdrawals,
  }) => EarningsSnapshot(
    overview: overview ?? this.overview,
    statistics: statistics,
    chart: chart,
    eligibility: eligibility ?? this.eligibility,
    payout: identical(payout, _keep) ? this.payout : payout as PayoutAccount?,
    transactions: transactions ?? this.transactions,
    withdrawals: withdrawals ?? this.withdrawals,
    loadingMoreTransactions:
        loadingMoreTransactions ?? this.loadingMoreTransactions,
    loadingMoreWithdrawals:
        loadingMoreWithdrawals ?? this.loadingMoreWithdrawals,
  );
}

const Object _keep = Object();

/// Everything the Earnings screen shows. Fails with a 403
/// [CustomerApiException] for members who are not paid hosts; the screen
/// shows its non-host state for that.
final earningsProvider =
    AsyncNotifierProvider.autoDispose<EarningsNotifier, EarningsSnapshot?>(
      EarningsNotifier.new,
    );

class EarningsNotifier extends AutoDisposeAsyncNotifier<EarningsSnapshot?> {
  String? _withdrawalKey;
  String? _withdrawalFingerprint;

  EarningsRepository get _repo => ref.read(earningsRepositoryProvider);

  @override
  Future<EarningsSnapshot?> build() async {
    final signedIn = ref.watch(
      sessionControllerProvider.select((session) => session.isAuthenticated),
    );
    if (!signedIn) return null;
    return _fetch();
  }

  Future<EarningsSnapshot> _fetch() async {
    // Overview first: it is the call that tells a non-host (403) apart.
    final overview = await _repo.overview();
    final rest = await Future.wait<Object?>([
      _repo.statistics(),
      _repo.chart(),
      _repo.eligibility(),
      _repo.payoutAccount(),
      _repo.transactions(),
      _repo.withdrawals(),
    ]);
    return EarningsSnapshot(
      overview: overview,
      statistics: rest[0]! as EarningsStatistics,
      chart: rest[1]! as EarningsChart,
      eligibility: rest[2]! as WithdrawalEligibility,
      payout: rest[3] as PayoutAccount?,
      transactions: rest[4]! as PagedList<EarningsTransaction>,
      withdrawals: rest[5]! as PagedList<WithdrawalRecord>,
    );
  }

  Future<void> reload() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_fetch);
  }

  Future<void> loadMoreTransactions() async {
    final current = state.valueOrNull;
    if (current == null ||
        current.loadingMoreTransactions ||
        !current.transactions.hasMore) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMoreTransactions: true));
    try {
      final page = await _repo.transactions(
        page: current.transactions.currentPage + 1,
      );
      final latest = state.valueOrNull ?? current;
      state = AsyncData(
        latest.copyWith(
          transactions: PagedList(
            items: [...latest.transactions.items, ...page.items],
            currentPage: page.currentPage,
            lastPage: page.lastPage,
          ),
          loadingMoreTransactions: false,
        ),
      );
    } on CustomerApiException {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.copyWith(loadingMoreTransactions: false));
      rethrow;
    }
  }

  Future<void> loadMoreWithdrawals() async {
    final current = state.valueOrNull;
    if (current == null ||
        current.loadingMoreWithdrawals ||
        !current.withdrawals.hasMore) {
      return;
    }
    state = AsyncData(current.copyWith(loadingMoreWithdrawals: true));
    try {
      final page = await _repo.withdrawals(
        page: current.withdrawals.currentPage + 1,
      );
      final latest = state.valueOrNull ?? current;
      state = AsyncData(
        latest.copyWith(
          withdrawals: PagedList(
            items: [...latest.withdrawals.items, ...page.items],
            currentPage: page.currentPage,
            lastPage: page.lastPage,
          ),
          loadingMoreWithdrawals: false,
        ),
      );
    } on CustomerApiException {
      final latest = state.valueOrNull ?? current;
      state = AsyncData(latest.copyWith(loadingMoreWithdrawals: false));
      rethrow;
    }
  }

  /// Saves the payout account (new accounts and edits both start unverified).
  /// Throws [CustomerApiException] with field errors on validation failure.
  Future<void> savePayoutAccount({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  }) async {
    final account = await _repo.savePayoutAccount(
      holderName: holderName,
      bankName: bankName,
      accountNumber: accountNumber,
      ifsc: ifsc,
    );
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(current.copyWith(payout: account));
      await _refreshEligibility();
    }
  }

  /// Requests a withdrawal. A retry of the same request reuses its
  /// idempotency key so a lost response can never create two payouts.
  Future<WithdrawalRecord> requestWithdrawal({
    required String amount,
    required int payoutAccountId,
  }) async {
    final fingerprint = '$amount|$payoutAccountId';
    if (_withdrawalFingerprint != fingerprint) {
      _withdrawalFingerprint = fingerprint;
      _withdrawalKey = uuidV4();
    }
    try {
      final record = await _repo.createWithdrawal(
        amount: amount,
        payoutAccountId: payoutAccountId,
        idempotencyKey: _withdrawalKey!,
      );
      _withdrawalFingerprint = null;
      _withdrawalKey = null;
      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            withdrawals: PagedList(
              items: [record, ...current.withdrawals.items],
              currentPage: current.withdrawals.currentPage,
              lastPage: current.withdrawals.lastPage,
            ),
          ),
        );
        await _refreshBalances();
      }
      return record;
    } on CustomerApiException catch (error) {
      if (error.fromApi) {
        _withdrawalFingerprint = null;
        _withdrawalKey = null;
      }
      rethrow;
    }
  }

  Future<void> _refreshEligibility() async {
    try {
      final eligibility = await _repo.eligibility();
      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncData(current.copyWith(eligibility: eligibility));
      }
    } on CustomerApiException {
      // Stale eligibility is corrected on the next reload.
    }
  }

  Future<void> _refreshBalances() async {
    try {
      final results = await Future.wait<Object?>([
        _repo.overview(),
        _repo.eligibility(),
      ]);
      final current = state.valueOrNull;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            overview: results[0]! as EarningsOverview,
            eligibility: results[1]! as WithdrawalEligibility,
          ),
        );
      }
    } on CustomerApiException {
      // The new withdrawal is already listed; balances refresh on reload.
    }
  }
}
