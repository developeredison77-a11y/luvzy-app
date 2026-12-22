import 'package:equatable/equatable.dart';

/// The host's balances. Amounts are the server's decimal rupee strings
/// ("1240.50"); the app never adds or compares them.
class EarningsOverview extends Equatable {
  const EarningsOverview({
    this.withdrawableBalance,
    this.lifetimeEarnings,
    this.totalWithdrawn,
    this.reservedWithdrawals,
    this.minimumWithdrawal,
    this.pendingEarnings,
    this.pendingNextReleaseAt,
    this.earningsHoldDays,
    this.payoutTargetDays,
    this.canWithdraw = false,
    this.dataAvailable = true,
  });

  final String? withdrawableBalance;
  final String? lifetimeEarnings;
  final String? totalWithdrawn;
  final String? reservedWithdrawals;
  final String? minimumWithdrawal;

  /// Earnings still held back; not part of [withdrawableBalance].
  final String? pendingEarnings;

  /// Legacy: always null since earnings became withdrawable at once.
  final DateTime? pendingNextReleaseAt;

  /// Legacy name for the informational payout window (no longer a hold).
  final int? earningsHoldDays;

  /// Informational days after a request in which it is usually paid; never a
  /// limit on withdrawing.
  final int? payoutTargetDays;
  final bool canWithdraw;
  final bool dataAvailable;

  @override
  List<Object?> get props => [
    withdrawableBalance,
    lifetimeEarnings,
    totalWithdrawn,
    reservedWithdrawals,
    minimumWithdrawal,
    pendingEarnings,
    pendingNextReleaseAt,
    earningsHoldDays,
    payoutTargetDays,
    canWithdraw,
    dataAvailable,
  ];
}
