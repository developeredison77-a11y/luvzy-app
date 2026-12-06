import 'dart:async';

import 'package:equatable/equatable.dart';

sealed class EarningsEvent extends Equatable {
  const EarningsEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load everything and follow realtime `earnings`.
final class EarningsStarted extends EarningsEvent {
  const EarningsStarted();
}

final class EarningsRetried extends EarningsEvent {
  const EarningsRetried();
}

/// Pull to refresh, a realtime change, or back from the withdraw or payout
/// page: reloads while the page stays on screen.
final class EarningsRefreshRequested extends EarningsEvent {
  const EarningsRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The chart's period changed (an [EarningsChartPeriod] value).
final class EarningsChartPeriodChanged extends EarningsEvent {
  const EarningsChartPeriodChanged(this.period);

  final String period;

  @override
  List<Object?> get props => [period];
}

final class EarningsMoreTransactionsRequested extends EarningsEvent {
  const EarningsMoreTransactionsRequested();
}

final class EarningsMoreWithdrawalsRequested extends EarningsEvent {
  const EarningsMoreWithdrawalsRequested();
}
