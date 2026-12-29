import '../../../../core/utils/json_read.dart';
import '../../domain/entities/earnings_overview.dart';
import '../../domain/entities/earnings_statistics.dart';
import '../../domain/entities/earnings_transaction.dart';
import '../../domain/entities/paged_result.dart';
import '../../domain/entities/payout_account.dart';
import '../../domain/entities/withdrawal.dart';

class EarningsOverviewModel extends EarningsOverview {
  const EarningsOverviewModel({
    super.withdrawableBalance,
    super.lifetimeEarnings,
    super.totalWithdrawn,
    super.reservedWithdrawals,
    super.minimumWithdrawal,
    super.pendingEarnings,
    super.pendingNextReleaseAt,
    super.earningsHoldDays,
    super.payoutTargetDays,
    super.canWithdraw,
    super.dataAvailable,
  });

  factory EarningsOverviewModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    final withdrawal = asMap(data['withdrawal']);
    return EarningsOverviewModel(
      withdrawableBalance: asStringOrNull(data['withdrawable_balance']),
      lifetimeEarnings: asStringOrNull(data['lifetime_earnings']),
      totalWithdrawn: asStringOrNull(data['total_withdrawn']),
      reservedWithdrawals: asStringOrNull(data['reserved_withdrawals']),
      minimumWithdrawal: asStringOrNull(withdrawal['minimum_amount']),
      pendingEarnings: asStringOrNull(data['pending_earnings']),
      pendingNextReleaseAt: asDate(data['pending_next_release_at']),
      earningsHoldDays: asIntOrNull(data['earnings_hold_days']),
      payoutTargetDays: asIntOrNull(data['payout_target_days']),
      canWithdraw: asBool(withdrawal['is_eligible']),
      dataAvailable: data['earnings_data_available'] != false,
    );
  }
}

class EarningsStatisticsModel extends EarningsStatistics {
  const EarningsStatisticsModel({super.today, super.thisWeek, super.thisMonth});

  factory EarningsStatisticsModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return EarningsStatisticsModel(
      today: _metric(data['today']),
      thisWeek: _metric(data['this_week']),
      thisMonth: _metric(data['this_month']),
    );
  }

  static EarningsMetric _metric(Object? json) {
    final map = asMap(json);
    final growth = map['growth_percentage'];
    return EarningsMetric(
      amount: asStringOrNull(map['amount']),
      growth: growth is num ? growth.toDouble() : null,
      available: asString(map['status'], 'available') == 'available',
    );
  }
}

class EarningsChartModel extends EarningsChart {
  const EarningsChartModel({super.points, super.total});

  factory EarningsChartModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return EarningsChartModel(
      total: asStringOrNull(data['total_earnings']),
      points: [
        for (final raw in asList(data['points']))
          ChartPoint(
            date: asString(asMap(raw)['date']),
            label: asString(asMap(raw)['label']),
            amount: double.tryParse(asString(asMap(raw)['earnings_amount'])),
          ),
      ],
    );
  }
}

class WithdrawalEligibilityModel extends WithdrawalEligibility {
  const WithdrawalEligibilityModel({
    super.eligible,
    super.minimum,
    super.maximum,
    super.withdrawable,
    super.pendingBalance,
    super.referralReviewBalance,
    super.pendingNextReleaseAt,
    super.earningsHoldDays,
    super.payoutTargetDays,
    super.checks,
    super.blockingReasons,
    super.fee,
  });

  factory WithdrawalEligibilityModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    final fee = asMap(data['withdrawal_fee']);
    return WithdrawalEligibilityModel(
      fee: WithdrawalFee(
        basisPoints: asInt(fee['service_fee_basis_points']),
        percent: asString(fee['service_fee_percent'], '0.00'),
        handlingCharge: asString(fee['handling_charge'], '0.00'),
        quoted: data['withdrawal_fee'] is Map,
        quotedHandlingCharge: fee['handling_charge'],
      ),
      eligible: asBool(data['is_eligible']),
      minimum: asStringOrNull(data['minimum_withdrawal']),
      maximum: asStringOrNull(data['maximum_withdrawal']),
      withdrawable: asStringOrNull(data['withdrawable_balance']),
      pendingBalance: asStringOrNull(data['pending_balance']),
      referralReviewBalance: asStringOrNull(data['referral_review_balance']),
      pendingNextReleaseAt: asDate(data['pending_next_release_at']),
      earningsHoldDays: asIntOrNull(data['earnings_hold_days']),
      payoutTargetDays: asIntOrNull(data['payout_target_days']),
      checks: [
        for (final raw in asList(data['checks']))
          EligibilityCheck(
            key: asString(asMap(raw)['key']),
            label: asString(asMap(raw)['label']),
            passed: asBool(asMap(raw)['passed']),
          ),
      ],
      blockingReasons: [
        for (final reason in asList(data['blocking_reasons'])) '$reason',
      ],
    );
  }
}

class PayoutAccountModel extends PayoutAccount {
  const PayoutAccountModel({
    required super.id,
    required super.bankName,
    required super.holderName,
    required super.maskedNumber,
    required super.ifsc,
    required super.verificationStatus,
  });

  factory PayoutAccountModel.fromJson(Object? json) {
    final map = asMap(json);
    return PayoutAccountModel(
      id: asInt(map['id']),
      bankName: asString(map['bank_name']),
      holderName: asString(map['account_holder_name']),
      maskedNumber: asString(map['masked_account_number']),
      ifsc: asString(map['ifsc_code']),
      verificationStatus: asString(map['verification_status'], 'pending'),
    );
  }
}

class EarningsTransactionModel extends EarningsTransaction {
  const EarningsTransactionModel({
    required super.id,
    required super.type,
    required super.amountPaise,
    super.date,
    super.reference,
    super.minutes,
    super.earnedPaise,
    super.reducedPaise,
    super.durationSeconds,
  });

  factory EarningsTransactionModel.fromJson(Object? json) {
    final map = asMap(json);
    return EarningsTransactionModel(
      id: asString(map['transaction_id']),
      type: asString(map['type'], 'adjustment'),
      amountPaise: asInt(map['host_earnings'] ?? map['finalized_amount']),
      date: asDate(map['date']),
      reference: asStringOrNull(map['interaction_reference']),
      minutes: _intOrNull(map['minutes']),
      earnedPaise: _intOrNull(map['earned_paise']),
      reducedPaise: _intOrNull(map['reduced_paise']),
      durationSeconds: _intOrNull(map['duration_seconds']),
    );
  }
}

/// A whole number, or null when the key is absent (older responses).
int? _intOrNull(Object? value) => value == null ? null : asInt(value);

class WithdrawalRecordModel extends WithdrawalRecord {
  const WithdrawalRecordModel({
    required super.id,
    required super.reference,
    required super.amount,
    required super.status,
    super.requestedAt,
    super.bankName,
    super.maskedAccount,
    super.rejectionReason,
    super.completedAt,
    super.settlementReference,
    super.hostMessage,
    super.cancelledAt,
    super.canCancel,
    super.suggestedPayoutAt,
    super.grossAmount,
    super.serviceFeePercent,
    super.serviceFeeAmount,
    super.handlingChargeAmount,
    super.netAmount,
    super.feeApplied,
  });

  factory WithdrawalRecordModel.fromJson(Object? json) {
    final map = asMap(json);
    final method = asMap(map['payout_method']);
    return WithdrawalRecordModel(
      id: asInt(map['id']),
      reference: asString(map['reference']),
      amount: asString(map['amount'], '0'),
      grossAmount: asStringOrNull(map['gross_amount']),
      serviceFeePercent: asString(map['service_fee_percent'], '0.00'),
      serviceFeeAmount: asString(map['service_fee_amount'], '0.00'),
      handlingChargeAmount: asString(map['handling_charge_amount'], '0.00'),
      netAmount: asStringOrNull(map['net_amount']),
      feeApplied: asBool(map['fee_applied']),
      status: asString(map['status'], 'pending'),
      requestedAt: asDate(map['requested_at']),
      bankName: asStringOrNull(method['bank_name']),
      maskedAccount: asStringOrNull(method['masked_account_number']),
      rejectionReason: asStringOrNull(map['rejection_reason']),
      completedAt: asDate(map['completed_at']),
      settlementReference: asStringOrNull(map['settlement_reference']),
      hostMessage: asStringOrNull(map['host_message']),
      cancelledAt: asDate(map['cancelled_at']),
      canCancel: asBool(map['can_cancel']),
      suggestedPayoutAt: asDate(map['suggested_payout_at']),
    );
  }
}

/// The earnings endpoints nest their paginator under `data`.
PagedResult<T> nestedPage<T>(
  Map<String, Object?> json,
  T Function(Object?) item,
) {
  final data = asMap(json['data']);
  return PagedResult(
    items: [for (final raw in asList(data['data'])) item(raw)],
    page: PageInfo(
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
    ),
  );
}
