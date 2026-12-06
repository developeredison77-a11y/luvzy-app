import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/earnings_overview.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/paged_result.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';

/// What the earnings page shows besides the two paged lists.
class EarningsData extends Equatable {
  const EarningsData({
    required this.overview,
    required this.statistics,
    required this.chart,
    required this.eligibility,
    required this.payout,
    this.chartPeriod = EarningsChartPeriod.week,
  });

  final EarningsOverview overview;
  final EarningsStatistics statistics;
  final EarningsChart chart;
  final WithdrawalEligibility eligibility;
  final PayoutAccount? payout;

  /// The [EarningsChartPeriod] that [chart] covers.
  final String chartPeriod;

  @override
  List<Object?> get props => [
    overview,
    statistics,
    chart,
    eligibility,
    payout,
    chartPeriod,
  ];
}

sealed class EarningsState extends Equatable {
  const EarningsState();

  @override
  List<Object?> get props => [];
}

final class EarningsInitial extends EarningsState {
  const EarningsInitial();
}

final class EarningsLoading extends EarningsState {
  const EarningsLoading();
}

/// Loading failed. A forbidden failure means the member is not a paid host.
final class EarningsFailure extends EarningsState {
  const EarningsFailure(this.failure);

  final Failure failure;

  bool get notHost => failure.kind == FailureKind.forbidden;

  @override
  List<Object?> get props => [failure];
}

final class EarningsLoaded extends EarningsState {
  const EarningsLoaded({
    required this.data,
    required this.transactions,
    required this.withdrawals,
    this.loadingMoreTransactions = false,
    this.loadingMoreWithdrawals = false,
    this.transactionsFailure,
    this.withdrawalsFailure,
  });

  final EarningsData data;
  final PagedResult<EarningsTransaction> transactions;
  final PagedResult<WithdrawalRecord> withdrawals;
  final bool loadingMoreTransactions;
  final bool loadingMoreWithdrawals;

  /// The latest failed "load more"; the items already shown stay.
  final Failure? transactionsFailure;
  final Failure? withdrawalsFailure;

  @override
  List<Object?> get props => [
    data,
    transactions,
    withdrawals,
    loadingMoreTransactions,
    loadingMoreWithdrawals,
    transactionsFailure,
    withdrawalsFailure,
  ];
}
