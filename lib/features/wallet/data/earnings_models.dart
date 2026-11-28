import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/text/english_text.dart';
import '../../../core/utils/json_read.dart';

/// Rupee amounts arrive as decimal strings ("1240.50"); null means the server
/// has no figure.
double? parseRupees(Object? value) {
  if (value == null) return null;
  return double.tryParse('$value');
}

/// INR in the selected language; "—" when unknown.
String formatRupees(Object? value) {
  final amount = value is num ? value.toDouble() : parseRupees(value);
  if (amount == null) return '—';
  final locale = EnglishText.instance.code == 'en'
      ? 'en_IN'
      : EnglishText.instance.code.replaceAll('-', '_');
  final decimals = amount == amount.roundToDouble() ? 0 : 2;
  try {
    return NumberFormat.currency(
      locale: locale,
      name: 'INR',
      symbol: '₹',
      decimalDigits: decimals,
    ).format(amount);
  } catch (_) {
    return NumberFormat.currency(
      locale: 'en_IN',
      name: 'INR',
      symbol: '₹',
      decimalDigits: decimals,
    ).format(amount);
  }
}

@immutable
class EarningsOverview {
  const EarningsOverview({
    this.withdrawableBalance,
    this.lifetimeEarnings,
    this.totalWithdrawn,
    this.reservedWithdrawals,
    this.minimumWithdrawal,
    this.canWithdraw = false,
    this.dataAvailable = true,
  });
  factory EarningsOverview.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    final withdrawal = asMap(data['withdrawal']);
    return EarningsOverview(
      withdrawableBalance: asStringOrNull(data['withdrawable_balance']),
      lifetimeEarnings: asStringOrNull(data['lifetime_earnings']),
      totalWithdrawn: asStringOrNull(data['total_withdrawn']),
      reservedWithdrawals: asStringOrNull(data['reserved_withdrawals']),
      minimumWithdrawal: asStringOrNull(withdrawal['minimum_amount']),
      canWithdraw: asBool(withdrawal['is_eligible']),
      dataAvailable: data['earnings_data_available'] != false,
    );
  }
  final String? withdrawableBalance;
  final String? lifetimeEarnings;
  final String? totalWithdrawn;
  final String? reservedWithdrawals;
  final String? minimumWithdrawal;
  final bool canWithdraw;
  final bool dataAvailable;
}

@immutable
class EarningsMetric {
  const EarningsMetric({this.amount, this.growth, this.available = true});
  factory EarningsMetric.fromJson(Object? json) {
    final map = asMap(json);
    final growth = map['growth_percentage'];
    return EarningsMetric(
      amount: asStringOrNull(map['amount']),
      growth: growth is num ? growth.toDouble() : null,
      available: asString(map['status'], 'available') == 'available',
    );
  }
  final String? amount;
  final double? growth;
  final bool available;
}

@immutable
class EarningsStatistics {
  const EarningsStatistics({
    this.today = const EarningsMetric(),
    this.thisWeek = const EarningsMetric(),
    this.thisMonth = const EarningsMetric(),
  });
  factory EarningsStatistics.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return EarningsStatistics(
      today: EarningsMetric.fromJson(data['today']),
      thisWeek: EarningsMetric.fromJson(data['this_week']),
      thisMonth: EarningsMetric.fromJson(data['this_month']),
    );
  }
  final EarningsMetric today;
  final EarningsMetric thisWeek;
  final EarningsMetric thisMonth;
}

@immutable
class ChartPoint {
  const ChartPoint({required this.date, required this.label, this.amount});
  final String date;
  final String label;
  final double? amount;
}

@immutable
class EarningsChart {
  const EarningsChart({this.points = const [], this.total});
  factory EarningsChart.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return EarningsChart(
      total: asStringOrNull(data['total_earnings']),
      points: asList(data['points']).whereType<Map>().map((raw) {
        final item = Map<String, Object?>.from(raw);
        return ChartPoint(
          date: asString(item['date']),
          label: asString(item['label']),
          amount: parseRupees(item['earnings_amount']),
        );
      }).toList(),
    );
  }
  final List<ChartPoint> points;
  final String? total;
}

@immutable
class EligibilityCheck {
  const EligibilityCheck({
    required this.key,
    required this.label,
    required this.passed,
  });
  final String key;
  final String label;
  final bool passed;
}

@immutable
class WithdrawalEligibility {
  const WithdrawalEligibility({
    this.eligible = false,
    this.minimum,
    this.maximum,
    this.withdrawable,
    this.checks = const [],
    this.blockingReasons = const [],
  });
  factory WithdrawalEligibility.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return WithdrawalEligibility(
      eligible: asBool(data['is_eligible']),
      minimum: asStringOrNull(data['minimum_withdrawal']),
      maximum: asStringOrNull(data['maximum_withdrawal']),
      withdrawable: asStringOrNull(data['withdrawable_balance']),
      checks: asList(data['checks']).whereType<Map>().map((raw) {
        final item = Map<String, Object?>.from(raw);
        return EligibilityCheck(
          key: asString(item['key']),
          label: asString(item['label']),
          passed: asBool(item['passed']),
        );
      }).toList(),
      blockingReasons: asList(
        data['blocking_reasons'],
      ).map((e) => '$e').toList(),
    );
  }
  final bool eligible;
  final String? minimum;
  final String? maximum;
  final String? withdrawable;
  final List<EligibilityCheck> checks;
  final List<String> blockingReasons;
}

@immutable
class PayoutAccount {
  const PayoutAccount({
    required this.id,
    required this.bankName,
    required this.holderName,
    required this.maskedNumber,
    required this.ifsc,
    required this.verificationStatus,
  });
  factory PayoutAccount.fromJson(Object? json) {
    final map = asMap(json);
    return PayoutAccount(
      id: asInt(map['id']),
      bankName: asString(map['bank_name']),
      holderName: asString(map['account_holder_name']),
      maskedNumber: asString(map['masked_account_number']),
      ifsc: asString(map['ifsc_code']),
      verificationStatus: asString(map['verification_status'], 'pending'),
    );
  }
  final int id;
  final String bankName;
  final String holderName;
  final String maskedNumber;
  final String ifsc;
  final String verificationStatus;
  bool get verified => verificationStatus == 'verified';
}

@immutable
class EarningsTransaction {
  const EarningsTransaction({
    required this.id,
    required this.type,
    required this.amountPaise,
    this.date,
    this.reference,
  });
  factory EarningsTransaction.fromJson(Map<String, Object?> json) =>
      EarningsTransaction(
        id: asString(json['transaction_id']),
        type: asString(json['type'], 'adjustment'),
        amountPaise: asInt(json['host_earnings'] ?? json['finalized_amount']),
        date: asDate(json['date']),
        reference: asStringOrNull(json['interaction_reference']),
      );
  final String id;

  /// `audio`, `video`, `call`, `chat` or `adjustment`.
  final String type;

  /// Signed rupees in paise.
  final int amountPaise;
  final DateTime? date;
  final String? reference;
  double get rupees => amountPaise / 100;
  bool get isCredit => amountPaise >= 0;
}

@immutable
class WithdrawalRecord {
  const WithdrawalRecord({
    required this.id,
    required this.reference,
    required this.amount,
    required this.status,
    this.requestedAt,
    this.bankName,
    this.maskedAccount,
    this.rejectionReason,
  });
  factory WithdrawalRecord.fromJson(Object? json) {
    final map = asMap(json);
    final method = asMap(map['payout_method']);
    return WithdrawalRecord(
      id: asInt(map['id']),
      reference: asString(map['reference']),
      amount: asString(map['amount'], '0'),
      status: asString(map['status'], 'pending'),
      requestedAt: asDate(map['requested_at']),
      bankName: asStringOrNull(method['bank_name']),
      maskedAccount: asStringOrNull(method['masked_account_number']),
      rejectionReason: asStringOrNull(map['rejection_reason']),
    );
  }
  final int id;
  final String reference;
  final String amount;
  final String status;
  final DateTime? requestedAt;
  final String? bankName;
  final String? maskedAccount;
  final String? rejectionReason;
}

@immutable
class PagedList<T> {
  const PagedList({
    this.items = const [],
    this.currentPage = 1,
    this.lastPage = 1,
  });
  final List<T> items;
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}
