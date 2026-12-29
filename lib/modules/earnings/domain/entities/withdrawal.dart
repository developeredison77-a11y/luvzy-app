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

/// The service fee the server takes from a withdrawal. No fee by default.
class WithdrawalFee extends Equatable {
  const WithdrawalFee({
    this.basisPoints = 0,
    this.percent = '0.00',
    this.handlingCharge = '0.00',
    this.quoted = false,
    this.quotedHandlingCharge,
  });

  final int basisPoints;

  /// The server's percent string, e.g. `5.00`.
  final String percent;

  /// Decimal rupee string.
  final String handlingCharge;

  /// The server sent this fee (not the no-fee default), so a withdrawal
  /// request echoes it back.
  final bool quoted;

  /// The server's `handling_charge` value exactly as received.
  final Object? quotedHandlingCharge;

  bool get enabled => basisPoints > 0;

  /// An estimate for the typed rupee [amount], in whole paise with half-up
  /// rounding; the server computes the real figures. Null when the fee is
  /// off, the amount is not a positive rupee amount, or nothing would be
  /// left to receive.
  WithdrawalFeePreview? preview(String amount) {
    if (!enabled) return null;
    final gross = _paise(amount.trim());
    if (gross == null || gross <= 0) return null;
    final fee = (gross * basisPoints + 5000) ~/ 10000;
    final handling = _paise(handlingCharge) ?? 0;
    final net = gross - fee - handling;
    if (net < 0) return null;
    return WithdrawalFeePreview(
      feePaise: fee,
      handlingPaise: handling,
      netPaise: net,
    );
  }

  static final _rupees = RegExp(r'^([0-9]{1,12})(?:\.([0-9]{0,2}))?$');

  static int? _paise(String value) {
    final match = _rupees.firstMatch(value);
    if (match == null) return null;
    final paise = (match[2] ?? '').padRight(2, '0');
    return int.parse(match[1]!) * 100 + int.parse(paise);
  }

  @override
  List<Object?> get props => [
    basisPoints,
    percent,
    handlingCharge,
    quoted,
    quotedHandlingCharge,
  ];
}

class WithdrawalFeePreview extends Equatable {
  const WithdrawalFeePreview({
    required this.feePaise,
    required this.handlingPaise,
    required this.netPaise,
  });

  final int feePaise;
  final int handlingPaise;
  final int netPaise;

  @override
  List<Object?> get props => [feePaise, handlingPaise, netPaise];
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
    this.referralReviewBalance,
    this.pendingNextReleaseAt,
    this.earningsHoldDays,
    this.payoutTargetDays,
    this.checks = const [],
    this.blockingReasons = const [],
    this.fee = const WithdrawalFee(),
  });

  final bool eligible;
  final String? minimum;
  final String? maximum;
  final String? withdrawable;

  /// Earnings still held back (not withdrawable yet).
  final String? pendingBalance;

  /// Referral earnings still under review (not withdrawable yet).
  final String? referralReviewBalance;
  final DateTime? pendingNextReleaseAt;
  final int? earningsHoldDays;
  final int? payoutTargetDays;
  final List<EligibilityCheck> checks;

  /// The server's texts for what blocks a withdrawal.
  final List<String> blockingReasons;
  final WithdrawalFee fee;

  @override
  List<Object?> get props => [
    eligible,
    minimum,
    maximum,
    withdrawable,
    pendingBalance,
    referralReviewBalance,
    pendingNextReleaseAt,
    earningsHoldDays,
    payoutTargetDays,
    checks,
    blockingReasons,
    fee,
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
    this.hostMessage,
    this.cancelledAt,
    this.canCancel = false,
    this.suggestedPayoutAt,
    String? grossAmount,
    this.serviceFeePercent = '0.00',
    this.serviceFeeAmount = '0.00',
    this.handlingChargeAmount = '0.00',
    String? netAmount,
    this.feeApplied = false,
  }) : grossAmount = grossAmount ?? amount,
       netAmount = netAmount ?? amount;

  final int id;
  final String reference;

  /// The server's decimal rupee string (before any fee).
  final String amount;
  final String grossAmount;
  final String serviceFeePercent;
  final String serviceFeeAmount;
  final String handlingChargeAmount;

  /// What is paid to the bank; equals [amount] without a fee.
  final String netAmount;
  final bool feeApplied;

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

  /// The review team's optional message for a rejected or failed request.
  final String? hostMessage;
  final DateTime? cancelledAt;

  /// Only a pending request can be cancelled (the server's answer).
  final bool canCancel;

  /// Informational "usually paid by" date (request date plus the payout
  /// target); never a deadline.
  final DateTime? suggestedPayoutAt;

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
    hostMessage,
    cancelledAt,
    canCancel,
    suggestedPayoutAt,
    grossAmount,
    serviceFeePercent,
    serviceFeeAmount,
    handlingChargeAmount,
    netAmount,
    feeApplied,
  ];
}
