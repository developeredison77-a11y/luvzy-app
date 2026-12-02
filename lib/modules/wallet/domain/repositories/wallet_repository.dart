import '../entities/checkout.dart';
import '../entities/coin_order.dart';
import '../entities/coin_package.dart';
import '../entities/paged_result.dart';
import '../entities/wallet_summary.dart';
import '../entities/wallet_transaction.dart';

/// The member's coins: balance, packs, ledger and purchases. Throws
/// `Failure`.
abstract interface class WalletRepository {
  Future<WalletSummary> wallet();

  Future<List<CoinPackage>> packages();

  Future<PagedResult<WalletTransaction>> transactions({
    int page = 1,
    int perPage = 20,
  });

  /// The member's coin purchases, newest first.
  Future<PagedResult<CoinOrder>> orders({int page = 1, int perPage = 20});

  Future<CreatedOrder> createOrder({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  });

  Future<VerifyResult> verify({
    required int orderId,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  });

  Future<void> reportFailure({
    required int orderId,
    required String reason,
    String? code,
    String? description,
    String? razorpayPaymentId,
  });

  Future<CoinOrder> order(int orderId);

  /// Fires when the wallet may have changed (realtime `wallet`, `calls`).
  Stream<void> watchChanges();
}
