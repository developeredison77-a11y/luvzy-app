import '../../../../core/api/api_exception.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/checkout.dart';
import '../../domain/entities/coin_order.dart';
import '../../domain/entities/coin_package.dart';
import '../../domain/entities/paged_result.dart';
import '../../domain/entities/play_order.dart';
import '../../domain/entities/wallet_summary.dart';
import '../../domain/entities/wallet_transaction.dart';
import '../../domain/repositories/wallet_repository.dart';
import '../datasources/wallet_remote_data_source.dart';
import '../models/wallet_models.dart';

class WalletRepositoryImpl implements WalletRepository {
  const WalletRepositoryImpl(this._remote, this._realtime);

  final WalletRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<WalletSummary> wallet() => guardApi(() async {
    return WalletSummaryModel.fromJson(await _remote.wallet());
  });

  @override
  Future<List<CoinPackage>> packages() => guardApi(() async {
    final json = await _remote.packages();
    return [
      for (final raw in asList(json['data'])) CoinPackageModel.fromJson(raw),
    ];
  });

  @override
  Future<PagedResult<WalletTransaction>> transactions({
    int page = 1,
    int perPage = 20,
  }) => guardApi(() async {
    final json = await _remote.transactions(page: page, perPage: perPage);
    return pagedFromJson(json, WalletTransactionModel.fromJson);
  });

  @override
  Future<PagedResult<CoinOrder>> orders({int page = 1, int perPage = 20}) =>
      guardApi(() async {
        final json = await _remote.orders(page: page, perPage: perPage);
        return pagedFromJson(json, CoinOrderModel.fromJson);
      });

  @override
  Future<CreatedOrder> createOrder({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  }) => guardApi(() async {
    final json = await _remote.createOrder(
      packageId: packageId,
      idempotencyKey: idempotencyKey,
      externalTransactionToken: externalTransactionToken,
    );
    final data = asMap(json['data']);
    return CreatedOrder(
      order: CoinOrderModel.fromJson(data['order']),
      checkout: CheckoutPayloadModel.fromJson(data['checkout']),
    );
  });

  @override
  Future<VerifyResult> verify({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) => guardApi(() async {
    final json = await _remote.verify(
      orderId: orderId,
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      razorpaySignature: razorpaySignature,
    );
    final data = asMap(json['data']);
    return VerifyResult(
      order: CoinOrderModel.fromJson(data['order']),
      balance: asIntOrNull(asMap(data['wallet'])['balance']),
    );
  });

  @override
  Future<PlayOrder> createPlayOrder({
    required int packageId,
    required String idempotencyKey,
  }) => guardApi(() async {
    return PlayOrderModel.fromJson(
      await _remote.createPlayOrder(
        packageId: packageId,
        idempotencyKey: idempotencyKey,
      ),
    );
  });

  @override
  Future<PlayVerifyResult> verifyPlayPurchase({
    required String purchaseToken,
    required String productId,
  }) async {
    try {
      return PlayVerifyResultModel.fromJson(
        await _remote.verifyPlayPurchase(
          purchaseToken: purchaseToken,
          productId: productId,
        ),
      );
    } on ApiException catch (error) {
      final failure = error.toFailure();
      throw failure.kind == FailureKind.validation && failure.reason != null
          ? PlayPurchaseRejectedFailure(failure)
          : failure;
    }
  }

  @override
  Future<void> reportFailure({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  }) => guardApi(
    () => _remote.reportFailure(
      orderId: orderId,
      reason: reason,
      code: code,
      description: description,
      razorpayPaymentId: razorpayPaymentId,
    ),
  );

  @override
  Future<CoinOrder> order(int orderId) => guardApi(() async {
    final data = asMap((await _remote.order(orderId))['data']);
    return CoinOrderModel.fromJson(data['order'] ?? data);
  });

  @override
  Stream<void> watchChanges() => _realtime.changesOf(const {
    RealtimeResource.wallet,
    RealtimeResource.calls,
  }, ownChannelOnly: true);
}
