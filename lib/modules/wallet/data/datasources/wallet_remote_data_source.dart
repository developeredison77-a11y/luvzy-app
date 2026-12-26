import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

class WalletRemoteDataSource {
  const WalletRemoteDataSource(this._api);

  final DioApiClient _api;

  /// `GET /wallet`.
  Future<Map<String, Object?>> wallet() => _api.get(ApiSupport.wallet);

  /// `GET /wallet/packages`.
  Future<Map<String, Object?>> packages() =>
      _api.get(ApiSupport.walletPackages);

  /// `GET /wallet/transactions?page&per_page`.
  Future<Map<String, Object?>> transactions({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.walletTransactions,
    query: {'page': page, 'per_page': perPage},
  );

  /// `GET /wallet/orders?page&per_page`.
  Future<Map<String, Object?>> orders({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.walletOrders,
    query: {'page': page, 'per_page': perPage},
  );

  /// `POST /wallet/orders` (`X-Client-Platform` is added by the client).
  Future<Map<String, Object?>> createOrder({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  }) => _api.post(
    ApiSupport.walletOrders,
    body: {
      'package_id': packageId,
      'idempotency_key': idempotencyKey,
      if (externalTransactionToken != null)
        'external_transaction_token': externalTransactionToken,
    },
  );

  /// `POST /wallet/orders/{id}/verify`: 200 paid, 202 processing.
  Future<Map<String, Object?>> verify({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) => _api.post(
    ApiSupport.walletOrderVerify(orderId),
    body: {
      'razorpay_order_id': razorpayOrderId,
      'razorpay_payment_id': razorpayPaymentId,
      'razorpay_signature': razorpaySignature,
    },
  );

  /// `POST /wallet/orders/{id}/failure`.
  Future<Map<String, Object?>> reportFailure({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  }) => _api.post(
    ApiSupport.walletOrderFailure(orderId),
    body: {
      'reason': reason,
      'code': code,
      'description': description,
      'razorpay_payment_id': razorpayPaymentId,
    },
  );

  /// `POST /wallet/play/orders`: 201 with `data.order` and `data.play`.
  /// Errors reach the caller as `ApiException`: 403 `play_billing_disabled`,
  /// 409 order expired, 422, 429 payments paused, 503.
  Future<Map<String, Object?>> createPlayOrder({
    required int packageId,
    required String idempotencyKey,
  }) => _api.post(
    ApiSupport.walletPlayOrders,
    body: {'package_id': packageId, 'idempotency_key': idempotencyKey},
  );

  /// `POST /wallet/play/purchases`: 200 credited, 202 still pending. 422
  /// carries a `reason` (`purchase_mismatch`, `purchase_cancelled`,
  /// `test_purchase_refused`, `quantity_unsupported`); 502/503 are
  /// `ApiErrorKind.unavailable` (retry later). Never log [purchaseToken].
  Future<Map<String, Object?>> verifyPlayPurchase({
    required String purchaseToken,
    required String productId,
  }) => _api.post(
    ApiSupport.walletPlayPurchases,
    body: {'purchase_token': purchaseToken, 'product_id': productId},
  );

  /// `GET /wallet/orders/{id}`.
  Future<Map<String, Object?>> order(int orderId) =>
      _api.get(ApiSupport.walletOrder(orderId));
}
