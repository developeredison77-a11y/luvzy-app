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

  /// When the next held earnings become withdrawable.
  final DateTime? pendingNextReleaseAt;

  /// Days new earnings are held before they are withdrawable.
  final int? earningsHoldDays;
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
    canWithdraw,
    dataAvailable,
  ];
}
