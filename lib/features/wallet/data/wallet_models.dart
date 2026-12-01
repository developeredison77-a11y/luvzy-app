import 'package:flutter/foundation.dart';

import '../../../core/utils/json_read.dart';

@immutable
class PaymentsInfo {
  const PaymentsInfo({
    required this.enabled,
    this.provider,
    this.mode,
    this.platform,
    this.unavailableReason,
  });
  factory PaymentsInfo.fromJson(Object? json) {
    final map = asMap(json);
    return PaymentsInfo(
      enabled: asBool(map['enabled']),
      provider: asStringOrNull(map['provider']),
      mode: asStringOrNull(map['mode']),
      platform: asStringOrNull(map['platform']),
      unavailableReason: asStringOrNull(map['unavailable_reason']),
    );
  }
  final bool enabled;
  final String? provider;
  final String? mode;

  /// `website`, `android` or `ios` as the server saw the request, if sent.
  final String? platform;

  /// `disabled`, `not_configured`, `platform_disabled`,
  /// `billing_not_enrolled` or null.
  final String? unavailableReason;
  bool get isTestMode => mode == 'test';

  /// True when the server withholds purchases for this app platform.
  bool get isPlatformBlocked => isPlatformBlockedReason(unavailableReason);
}

/// Reasons for which the app shows the neutral "not available in the app yet"
/// copy rather than a generic outage message.
bool isPlatformBlockedReason(String? reason) =>
    reason == 'platform_disabled' || reason == 'billing_not_enrolled';

@immutable
class WalletSummary {
  const WalletSummary({required this.balance, required this.payments});
  factory WalletSummary.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return WalletSummary(
      balance: asInt(data['balance']),
      payments: PaymentsInfo.fromJson(data['payments']),
    );
  }
  final int balance;
  final PaymentsInfo payments;
}

@immutable
class CoinPackage {
  const CoinPackage({
    required this.id,
    required this.code,
    required this.name,
    required this.coins,
    required this.bonusCoins,
    required this.totalCoins,
    required this.priceMinor,
    required this.currency,
    this.label,
  });
  factory CoinPackage.fromJson(Map<String, Object?> json) {
    final coins = asInt(json['coins']);
    final bonus = asInt(json['bonus_coins']);
    return CoinPackage(
      id: asInt(json['id']),
      code: asString(json['code']),
      name: asString(json['name']),
      coins: coins,
      bonusCoins: bonus,
      totalCoins: asInt(json['total_coins'], coins + bonus),
      priceMinor: asInt(json['price_minor']),
      currency: asString(json['currency'], 'INR'),
      label: asStringOrNull(json['label']),
    );
  }
  final int id;
  final String code;
  final String name;
  final int coins;
  final int bonusCoins;
  final int totalCoins;
  final int priceMinor;
  final String currency;
  final String? label;

  /// Whole rupees without decimals, otherwise two decimals (e.g. 20 or 49.50).
  String get priceText {
    final symbol = currency == 'INR' ? '₹' : '$currency ';
    final whole = priceMinor ~/ 100;
    final paise = priceMinor % 100;
    return paise == 0
        ? '$symbol$whole'
        : '$symbol$whole.${paise.toString().padLeft(2, '0')}';
  }
}

@immutable
class PageMeta {
  const PageMeta({required this.currentPage, required this.lastPage});
  factory PageMeta.fromJson(Object? json) {
    final map = asMap(json);
    return PageMeta(
      currentPage: asInt(map['current_page'], 1),
      lastPage: asInt(map['last_page'], 1),
    );
  }
  final int currentPage;
  final int lastPage;
  bool get hasMore => currentPage < lastPage;
}

@immutable
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.direction,
    required this.coins,
    required this.balanceAfter,
    required this.type,
    required this.description,
    this.createdAt,
  });
  factory WalletTransaction.fromJson(Map<String, Object?> json) =>
      WalletTransaction(
        id: asString(json['id']),
        direction: asString(json['direction'], 'credit'),
        coins: asInt(json['coins']),
        balanceAfter: asInt(json['balance_after']),
        type: asString(json['type'], 'other'),
        description: asString(json['description']),
        createdAt: asDate(json['created_at']),
      );
  final String id;
  final String direction;
  final int coins;
  final int balanceAfter;
  final String type;
  final String description;
  final DateTime? createdAt;
  bool get isCredit => direction == 'credit';
}

@immutable
class TransactionsPage {
  const TransactionsPage({required this.items, required this.meta});
  factory TransactionsPage.fromJson(Map<String, Object?> json) =>
      TransactionsPage(
        items: asList(json['data'])
            .whereType<Map>()
            .map(
              (e) => WalletTransaction.fromJson(Map<String, Object?>.from(e)),
            )
            .toList(growable: false),
        meta: PageMeta.fromJson(json['meta']),
      );
  final List<WalletTransaction> items;
  final PageMeta meta;
}

enum PurchaseStatus { created, processing, paid, failed, refunded, other }

@immutable
class PurchaseOrder {
  const PurchaseOrder({
    required this.id,
    required this.status,
    required this.packageName,
    required this.coins,
    this.failureReason,
  });
  factory PurchaseOrder.fromJson(Object? json) {
    final map = asMap(json);
    return PurchaseOrder(
      id: asInt(map['id']),
      status: switch (asString(map['status'])) {
        'created' => PurchaseStatus.created,
        'processing' => PurchaseStatus.processing,
        'paid' => PurchaseStatus.paid,
        'failed' => PurchaseStatus.failed,
        'refunded' || 'partially_refunded' => PurchaseStatus.refunded,
        _ => PurchaseStatus.other,
      },
      packageName: asString(map['package_name']),
      coins: asInt(map['coins']),
      failureReason: asStringOrNull(map['failure_reason']),
    );
  }
  final int id;
  final PurchaseStatus status;
  final String packageName;
  final int coins;
  final String? failureReason;
}

/// Server-built Razorpay Checkout options. Only the public key id is present;
/// the secret never reaches the client.
@immutable
class CheckoutPayload {
  const CheckoutPayload({
    required this.key,
    required this.orderId,
    required this.amount,
    required this.currency,
    required this.name,
    required this.description,
    required this.prefill,
    required this.notes,
  });
  factory CheckoutPayload.fromJson(Object? json) {
    final map = asMap(json);
    return CheckoutPayload(
      key: asString(map['key']),
      orderId: asString(map['order_id']),
      amount: asInt(map['amount']),
      currency: asString(map['currency'], 'INR'),
      name: asString(map['name'], 'Luvzy'),
      description: asString(map['description']),
      prefill: asMap(map['prefill']),
      notes: asMap(map['notes']),
    );
  }
  final String key;
  final String orderId;
  final int amount;
  final String currency;
  final String name;
  final String description;
  final Map<String, Object?> prefill;
  final Map<String, Object?> notes;

  Map<String, Object?> toCheckoutOptions() => {
    'key': key,
    'amount': amount,
    'currency': currency,
    'order_id': orderId,
    'name': name,
    'description': description,
    'prefill': prefill,
    'notes': notes,
  };
}

@immutable
class CreatedOrder {
  const CreatedOrder({required this.order, required this.checkout});
  final PurchaseOrder order;
  final CheckoutPayload checkout;
}

@immutable
class VerifyResult {
  const VerifyResult({required this.order, this.balance});
  final PurchaseOrder order;
  final int? balance;
}
