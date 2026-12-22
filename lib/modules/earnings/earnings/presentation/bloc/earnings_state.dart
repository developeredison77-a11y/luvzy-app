import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/earnings_overview.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../../../domain/entities/earnings_transaction.dart';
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
  });

  final EarningsOverview overview;
  final EarningsStatistics statistics;
  final EarningsChart chart;
  final WithdrawalEligibility eligibility;
  final PayoutAccount? payout;

  @override
  List<Object?> get props => [overview, statistics, chart, eligibility, payout];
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

/// Where one tab's list stands.
enum EarningsListStatus {
  /// Not asked for yet (the Withdrawals tab before it is first opened).
  idle,

  /// The first page is on its way.
  loading,

  /// The first page is in; [EarningsPagedList.items] may still be empty.
  ready,

  /// The first page failed; see [EarningsPagedList.failure].
  failed,
}

/// One tab's rows and paging state.
class EarningsPagedList<T> extends Equatable {
  const EarningsPagedList({
    required this.status,
    this.items = const [],
    this.hasMore = false,
    this.loadingMore = false,
    this.failure,
    this.moreFailure,
  });

  const EarningsPagedList.idle() : this(status: EarningsListStatus.idle);

  final EarningsListStatus status;
  final List<T> items;
  final bool hasMore;
  final bool loadingMore;

  /// Why the first page failed (status [EarningsListStatus.failed]).
  final Failure? failure;

  /// The latest failed "next page"; the rows already shown stay.
  final Failure? moreFailure;

  /// Whether scrolling near the end should ask for the next page.
  bool get canLoadMore =>
      status == EarningsListStatus.ready &&
      hasMore &&
      !loadingMore &&
      moreFailure == null;

  @override
  List<Object?> get props => [
    status,
    items,
    hasMore,
    loadingMore,
    failure,
    moreFailure,
  ];
}

/// The result of the last withdrawal cancel, shown once as a toast.
enum WithdrawalCancelNotice { idle, cancelled, failed }

final class EarningsLoaded extends EarningsState {
  const EarningsLoaded({
    required this.data,
    required this.transactions,
    required this.withdrawals,
    this.cancellingId,
    this.cancelNotice = WithdrawalCancelNotice.idle,
    this.cancelFailure,
  });

  final EarningsData data;
  final EarningsPagedList<EarningsTransaction> transactions;
  final EarningsPagedList<WithdrawalRecord> withdrawals;

  /// The withdrawal whose cancel request is on its way.
  final int? cancellingId;
  final WithdrawalCancelNotice cancelNotice;

  /// Why the cancel failed (notice [WithdrawalCancelNotice.failed]).
  final Failure? cancelFailure;

  @override
  List<Object?> get props => [
    data,
    transactions,
    withdrawals,
    cancellingId,
    cancelNotice,
    cancelFailure,
  ];
}
