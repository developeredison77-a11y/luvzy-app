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

/// Pull to refresh: reloads the summary and starts both lists over from page
/// 1 (the withdrawals list only when its tab was opened before).
final class EarningsRefreshRequested extends EarningsEvent {
  const EarningsRefreshRequested({this.done});

  final Completer<void>? done;
}

/// A realtime change, or back from the withdraw or payout page: refreshes the
/// summary and merges the newest page into each loaded list, keeping the rows
/// already on screen.
final class EarningsChanged extends EarningsEvent {
  const EarningsChanged();
}

final class EarningsMoreTransactionsRequested extends EarningsEvent {
  const EarningsMoreTransactionsRequested();
}

final class EarningsMoreTransactionsRetried extends EarningsEvent {
  const EarningsMoreTransactionsRetried();
}

/// The Withdrawals tab was opened: loads its first page once.
final class EarningsWithdrawalsOpened extends EarningsEvent {
  const EarningsWithdrawalsOpened();
}

/// The Withdrawals tab's first page failed: try again.
final class EarningsWithdrawalsRetried extends EarningsEvent {
  const EarningsWithdrawalsRetried();
}

final class EarningsMoreWithdrawalsRequested extends EarningsEvent {
  const EarningsMoreWithdrawalsRequested();
}

final class EarningsMoreWithdrawalsRetried extends EarningsEvent {
  const EarningsMoreWithdrawalsRetried();
}

/// The host confirmed cancelling her pending withdrawal request [id]. Ignored
/// while another cancel is running.
final class EarningsWithdrawalCancelRequested extends EarningsEvent {
  const EarningsWithdrawalCancelRequested(this.id);

  final int id;

  @override
  List<Object?> get props => [id];
}

/// The page showed the cancel result; back to no notice.
final class EarningsCancelNoticeDismissed extends EarningsEvent {
  const EarningsCancelNoticeDismissed();
}
