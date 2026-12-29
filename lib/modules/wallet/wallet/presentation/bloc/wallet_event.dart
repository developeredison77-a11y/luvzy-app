import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/usecases/recover_play_purchases.dart';

sealed class WalletEvent extends Equatable {
  const WalletEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load everything and follow live updates.
final class WalletStarted extends WalletEvent {
  const WalletStarted();
}

/// Retry the balance after it failed to load.
final class WalletSummaryRetried extends WalletEvent {
  const WalletSummaryRetried();
}

final class WalletPackagesRetried extends WalletEvent {
  const WalletPackagesRetried();
}

final class WalletTransactionsRetried extends WalletEvent {
  const WalletTransactionsRetried();
}

final class WalletOrdersRetried extends WalletEvent {
  const WalletOrdersRetried();
}

/// Pull to refresh, a realtime change, a finished call or a finished
/// purchase: reloads while the page stays on screen. [includeSummary] is
/// false when the balance is already known (the server sent it).
final class WalletRefreshRequested extends WalletEvent {
  const WalletRefreshRequested({
    this.includeSummary = true,
    this.includePackages = false,
    this.done,
  });

  final bool includeSummary;
  final bool includePackages;
  final Completer<void>? done;

  @override
  List<Object?> get props => [includeSummary, includePackages];
}

/// The server reported the balance in another answer (a purchase, a call).
final class WalletBalanceApplied extends WalletEvent {
  const WalletBalanceApplied(this.balance);

  final int balance;

  @override
  List<Object?> get props => [balance];
}

/// The Orders tab was opened: its first page loads on the first open.
final class WalletOrdersOpened extends WalletEvent {
  const WalletOrdersOpened();
}

/// Scrolled near the end of the coin ledger.
final class WalletMoreTransactionsRequested extends WalletEvent {
  const WalletMoreTransactionsRequested();
}

final class WalletMoreOrdersRequested extends WalletEvent {
  const WalletMoreOrdersRequested();
}

/// Try again after the next ledger page failed.
final class WalletMoreTransactionsRetried extends WalletEvent {
  const WalletMoreTransactionsRetried();
}

/// Try again after the next purchases page failed.
final class WalletMoreOrdersRetried extends WalletEvent {
  const WalletMoreOrdersRetried();
}

/// A pack was tapped without a Google Play price: ask Play again.
final class WalletPlayPricesRequested extends WalletEvent {
  const WalletPlayPricesRequested();
}

/// Look for Play purchases of this member that the server has not credited
/// yet (wallet load, app resume, a purchase that needs recovery, a Play
/// purchase update while no purchase is running). [force] skips the
/// minimum time between automatic runs; one run at a time still holds.
final class WalletPlayRecoveryRequested extends WalletEvent {
  const WalletPlayRecoveryRequested({this.force = false});

  final bool force;

  @override
  List<Object?> get props => [force];
}

/// A recovery run finished (the bloc's own follow-up).
final class WalletPlayRecoveryFinished extends WalletEvent {
  const WalletPlayRecoveryFinished(this.summary);

  final PlayRecoverySummary summary;

  @override
  List<Object?> get props => [summary];
}
