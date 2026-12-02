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

  /// `GET /wallet/orders/{id}`.
  Future<Map<String, Object?>> order(int orderId) =>
      _api.get(ApiSupport.walletOrder(orderId));
}
