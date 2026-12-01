import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'wallet_models.dart';

final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => WalletRepository(ref.watch(customerApiProvider)),
);

class WalletRepository {
  const WalletRepository(this._api);
  final CustomerApi _api;

  Future<WalletSummary> wallet() async =>
      WalletSummary.fromJson(await _api.get('/wallet'));

  Future<List<CoinPackage>> packages() async {
    final response = await _api.get('/wallet/packages');
    return asList(response['data'])
        .whereType<Map>()
        .map((e) => CoinPackage.fromJson(Map<String, Object?>.from(e)))
        .toList(growable: false);
  }

  Future<TransactionsPage> transactions({
    int page = 1,
    int perPage = 20,
  }) async => TransactionsPage.fromJson(
    await _api.get(
      '/wallet/transactions',
      query: {'page': page, 'per_page': perPage},
    ),
  );

  Future<CreatedOrder> createOrder({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  }) async {
    final response = await _api.post(
      '/wallet/orders',
      body: {
        'package_id': packageId,
        'idempotency_key': idempotencyKey,
        if (externalTransactionToken != null)
          'external_transaction_token': externalTransactionToken,
      },
    );
    final data = asMap(response['data']);
    return CreatedOrder(
      order: PurchaseOrder.fromJson(data['order']),
      checkout: CheckoutPayload.fromJson(data['checkout']),
    );
  }

  /// Returns the order with `paid` (200) or `processing` (202) status.
  Future<VerifyResult> verify({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final response = await _api.post(
      '/wallet/orders/$orderId/verify',
      body: {
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
      },
    );
    final data = asMap(response['data']);
    return VerifyResult(
      order: PurchaseOrder.fromJson(data['order']),
      balance: asIntOrNull(asMap(data['wallet'])['balance']),
    );
  }

  Future<void> reportFailure({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  }) async {
    await _api.post(
      '/wallet/orders/$orderId/failure',
      body: {
        'reason': reason,
        'code': code,
        'description': description,
        'razorpay_payment_id': razorpayPaymentId,
      },
    );
  }

  Future<PurchaseOrder> order(int orderId) async {
    final response = await _api.get('/wallet/orders/$orderId');
    final data = asMap(response['data']);
    return PurchaseOrder.fromJson(data['order'] ?? data);
  }
}
