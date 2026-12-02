import '../entities/checkout.dart';
import '../repositories/wallet_repository.dart';

/// Creates a coin order. A retry with the same [idempotencyKey] returns the
/// same order, so a lost answer never charges twice.
class CreateCoinOrder {
  const CreateCoinOrder(this._repository);

  final WalletRepository _repository;

  Future<CreatedOrder> call({
    required int packageId,
    required String idempotencyKey,
    String? externalTransactionToken,
  }) => _repository.createOrder(
    packageId: packageId,
    idempotencyKey: idempotencyKey,
    externalTransactionToken: externalTransactionToken,
  );
}
