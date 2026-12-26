import '../../../../core/utils/json_read.dart';
import '../../domain/entities/checkout.dart';
import '../../domain/entities/coin_order.dart';
import '../../domain/entities/coin_package.dart';
import '../../domain/entities/paged_result.dart';
import '../../domain/entities/payments_info.dart';
import '../../domain/entities/play_order.dart';
import '../../domain/entities/wallet_summary.dart';
import '../../domain/entities/wallet_transaction.dart';

class PaymentsInfoModel extends PaymentsInfo {
  const PaymentsInfoModel({
    required super.enabled,
    super.provider,
    super.mode,
    super.platform,
    super.unavailableReason,
    super.playBillingEnabled,
    super.alternativeBilling,
    super.playAccountId,
  });

  factory PaymentsInfoModel.fromJson(Object? json) {
    final map = asMap(json);
    final play = asMap(map['play_billing']);
    return PaymentsInfoModel(
      enabled: asBool(map['enabled']),
      provider: asStringOrNull(map['provider']),
      mode: asStringOrNull(map['mode']),
      platform: asStringOrNull(map['platform']),
      unavailableReason: asStringOrNull(map['unavailable_reason']),
      playBillingEnabled: asBool(play['enabled']),
      alternativeBilling: asBool(play['alternative_billing']),
      playAccountId: asStringOrNull(play['obfuscated_account_id']),
    );
  }
}

class WalletSummaryModel extends WalletSummary {
  const WalletSummaryModel({required super.balance, required super.payments});

  factory WalletSummaryModel.fromJson(Map<String, Object?> json) {
    final data = asMap(json['data']);
    return WalletSummaryModel(
      balance: asInt(data['balance']),
      payments: PaymentsInfoModel.fromJson(data['payments']),
    );
  }
}

class CoinPackageModel extends CoinPackage {
  const CoinPackageModel({
    required super.id,
    required super.code,
    required super.name,
    required super.coins,
    required super.bonusCoins,
    required super.totalCoins,
    required super.priceMinor,
    required super.currency,
    super.label,
    super.imageUrl,
    super.playProductId,
  });

  factory CoinPackageModel.fromJson(Object? json) {
    final map = asMap(json);
    final coins = asInt(map['coins']);
    final bonus = asInt(map['bonus_coins']);
    return CoinPackageModel(
      id: asInt(map['id']),
      code: asString(map['code']),
      name: asString(map['name']),
      coins: coins,
      bonusCoins: bonus,
      totalCoins: asInt(map['total_coins'], coins + bonus),
      priceMinor: asInt(map['price_minor']),
      currency: asString(map['currency'], 'INR'),
      label: asStringOrNull(map['label']),
      imageUrl: _httpUrlOrNull(map['image_url']),
      playProductId: asStringOrNull(map['play_product_id']),
    );
  }
}

class WalletTransactionModel extends WalletTransaction {
  const WalletTransactionModel({
    required super.id,
    required super.direction,
    required super.coins,
    required super.balanceAfter,
    required super.type,
    required super.description,
    super.createdAt,
  });

  factory WalletTransactionModel.fromJson(Object? json) {
    final map = asMap(json);
    return WalletTransactionModel(
      id: asString(map['id']),
      direction: asString(map['direction'], 'credit'),
      coins: asInt(map['coins']),
      balanceAfter: asInt(map['balance_after']),
      type: asString(map['type'], 'other'),
      description: asString(map['description']),
      createdAt: asDate(map['created_at']),
    );
  }
}

class CoinOrderModel extends CoinOrder {
  const CoinOrderModel({
    required super.id,
    required super.status,
    required super.packageName,
    required super.coins,
    super.amountMinor,
    super.currency,
    super.createdAt,
    super.paidAt,
    super.failureReason,
    super.refundedMinor,
  });

  factory CoinOrderModel.fromJson(Object? json) {
    final map = asMap(json);
    return CoinOrderModel(
      id: asInt(map['id']),
      status: switch (asString(map['status'])) {
        'created' => CoinOrderStatus.created,
        'processing' => CoinOrderStatus.processing,
        'paid' => CoinOrderStatus.paid,
        'failed' => CoinOrderStatus.failed,
        'expired' => CoinOrderStatus.expired,
        'refunded' => CoinOrderStatus.refunded,
        'partially_refunded' => CoinOrderStatus.partiallyRefunded,
        _ => CoinOrderStatus.other,
      },
      packageName: asString(map['package_name']),
      coins: asInt(map['coins']),
      amountMinor: asInt(map['amount_minor']),
      currency: asString(map['currency'], 'INR'),
      createdAt: asDate(map['created_at']),
      paidAt: asDate(map['paid_at']),
      failureReason: asStringOrNull(map['failure_reason']),
      refundedMinor: asIntOrNull(map['refunded_minor']),
    );
  }
}

class CheckoutPayloadModel extends CheckoutPayload {
  const CheckoutPayloadModel({
    required super.key,
    required super.orderId,
    required super.amount,
    required super.currency,
    required super.name,
    required super.description,
    required super.prefill,
    required super.notes,
  });

  factory CheckoutPayloadModel.fromJson(Object? json) {
    final map = asMap(json);
    return CheckoutPayloadModel(
      key: asString(map['key']),
      orderId: asString(map['order_id']),
      amount: asInt(map['amount']),
      currency: asString(map['currency'], 'INR'),
      // The checkout title is the brand name, not translated.
      name: asString(map['name'], 'Luvzy'),
      description: asString(map['description']),
      prefill: asMap(map['prefill']),
      notes: asMap(map['notes']),
    );
  }
}

/// Paginator of a wallet list: `data` plus `meta.current_page/last_page`.
PagedResult<T> pagedFromJson<T>(
  Map<String, Object?> json,
  T Function(Object?) item,
) {
  final meta = asMap(json['meta']);
  return PagedResult(
    items: [for (final raw in asList(json['data'])) item(raw)],
    page: PageInfo(
      currentPage: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
    ),
  );
}

/// [value] when it is a non-empty http(s) URL with a host; otherwise null
/// (missing, empty, not a string, or another scheme).
String? _httpUrlOrNull(Object? value) {
  if (value is! String) return null;
  final text = value.trim();
  final uri = Uri.tryParse(text);
  if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return null;
  final scheme = uri.scheme.toLowerCase();
  return scheme == 'http' || scheme == 'https' ? text : null;
}

/// Answer of `POST /wallet/play/orders` (`data.order` and `data.play`).
class PlayOrderModel extends PlayOrder {
  const PlayOrderModel({
    required super.order,
    required super.productId,
    required super.obfuscatedAccountId,
    required super.obfuscatedProfileId,
  });

  factory PlayOrderModel.fromJson(Object? json) {
    final data = asMap(asMap(json)['data']);
    final play = asMap(data['play']);
    return PlayOrderModel(
      order: CoinOrderModel.fromJson(data['order']),
      productId: asString(play['product_id']),
      obfuscatedAccountId: asString(play['obfuscated_account_id']),
      obfuscatedProfileId: asString(play['obfuscated_profile_id']),
    );
  }
}

/// Answer of `POST /wallet/play/purchases`. The status code is not exposed by
/// the API client, so a 202 is told by its order still being `processing`
/// (same rule as the Razorpay verify answer).
class PlayVerifyResultModel extends PlayVerifyResult {
  const PlayVerifyResultModel({
    required super.order,
    required super.pending,
    super.balance,
    super.consumed,
  });

  factory PlayVerifyResultModel.fromJson(Object? json) {
    final data = asMap(asMap(json)['data']);
    final order = CoinOrderModel.fromJson(data['order']);
    return PlayVerifyResultModel(
      order: order,
      pending: order.status == CoinOrderStatus.processing,
      balance: asIntOrNull(asMap(data['wallet'])['balance']),
      consumed: asBool(data['consumed']),
    );
  }
}
