import '../../../../core/errors/failure.dart';
import '../entities/checkout.dart';
import '../entities/coin_order.dart';
import '../entities/coin_package.dart';
import '../entities/paged_result.dart';
import '../entities/play_order.dart';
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

  /// Creates (or replays, by [idempotencyKey]) a Google Play coin order.
  /// Throws `Failure`: 403 `play_billing_disabled` (forbidden), 409
  /// `order_expired` (conflict), 429 `payments_paused` (rateLimited), 503
  /// (unavailable).
  Future<PlayOrder> createPlayOrder({
    required int packageId,
    required String idempotencyKey,
  });

  /// Has the server verify a Play purchase: credited, or pending (202).
  /// Throws [PlayPurchaseRejectedFailure] for a typed 422, and `Failure`
  /// `unavailable` (502/503, Google unreachable) when a retry may succeed.
  /// Never log [purchaseToken].
  Future<PlayVerifyResult> verifyPlayPurchase({
    required String purchaseToken,
    required String productId,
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

/// A 422 from `POST /wallet/play/purchases`: the server refused the Play
/// purchase for a known [rejection]. Thrown by
/// [WalletRepository.verifyPlayPurchase] in place of a plain [Failure].
class PlayPurchaseRejectedFailure extends Failure {
  PlayPurchaseRejectedFailure(Failure source)
    : rejection = PlayPurchaseRejection.fromReason(source.reason),
      super(
        source.kind,
        statusCode: source.statusCode,
        code: source.code,
        reason: source.reason,
        serverMessage: source.serverMessage,
        fieldErrors: source.fieldErrors,
        requiredCoins: source.requiredCoins,
        balance: source.balance,
      );

  final PlayPurchaseRejection rejection;
}
