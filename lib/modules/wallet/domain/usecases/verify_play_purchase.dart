import '../entities/play_order.dart';
import '../repositories/wallet_repository.dart';

/// Sends a Play purchase for the server to verify, credit and consume.
/// Never log [purchaseToken].
class VerifyPlayPurchase {
  const VerifyPlayPurchase(this._repository);

  final WalletRepository _repository;

  Future<PlayVerifyResult> call({
    required String purchaseToken,
    required String productId,
  }) => _repository.verifyPlayPurchase(
    purchaseToken: purchaseToken,
    productId: productId,
  );
}
