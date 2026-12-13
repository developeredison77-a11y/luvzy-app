import 'package:equatable/equatable.dart';

class EligibilityCheck extends Equatable {
  const EligibilityCheck({
    required this.key,
    required this.label,
    required this.passed,
  });

  final String key;

  /// The server's text.
  final String label;
  final bool passed;

  @override
  List<Object?> get props => [key, label, passed];
}

/// Whether the host may withdraw now and within which limits (the
/// server's decision and numbers).
class WithdrawalEligibility extends Equatable {
  const WithdrawalEligibility({
    this.eligible = false,
    this.minimum,
    this.maximum,
    this.withdrawable,
    this.pendingBalance,
    this.pendingNextReleaseAt,
    this.earningsHoldDays,
    this.checks = const [],
    this.blockingReasons = const [],
  });

  final bool eligible;
  final String? minimum;
  final String? maximum;
  final String? withdrawable;

  /// Earnings still held back (not withdrawable yet).
  final String? pendingBalance;
  final DateTime? pendingNextReleaseAt;
  final int? earningsHoldDays;
  final List<EligibilityCheck> checks;

  /// The server's texts for what blocks a withdrawal.
  final List<String> blockingReasons;

  @override
  List<Object?> get props => [
    eligible,
    minimum,
    maximum,
    withdrawable,
    pendingBalance,
    pendingNextReleaseAt,
    earningsHoldDays,
    checks,
    blockingReasons,
  ];
}

/// A withdrawal request as the server lists it.
class WithdrawalRecord extends Equatable {
  const WithdrawalRecord({
    required this.id,
    required this.reference,
    required this.amount,
    required this.status,
    this.requestedAt,
    this.bankName,
    this.maskedAccount,
    this.rejectionReason,
    this.completedAt,
    this.settlementReference,
  });

  final int id;
  final String reference;

  /// The server's decimal rupee string.
  final String amount;

  /// `pending`, `processing`, `approved`, `completed`, `rejected`,
  /// `failed`, `cancelled`, or a status this app does not know.
  final String status;
  final DateTime? requestedAt;
  final String? bankName;

  /// Only the masked number the server sends.
  final String? maskedAccount;
  final String? rejectionReason;

  /// Set once the payout is paid.
  final DateTime? completedAt;

  /// The bank's settlement reference of a paid withdrawal.
  final String? settlementReference;

  @override
  List<Object?> get props => [
    id,
    reference,
    amount,
    status,
    requestedAt,
    bankName,
    maskedAccount,
    rejectionReason,
    completedAt,
    settlementReference,
  ];
}
