import '../entities/play_order.dart';
import '../repositories/wallet_repository.dart';

/// Creates a Google Play coin order. A retry with the same [idempotencyKey]
/// returns the same order, so a lost answer never creates two.
class CreatePlayOrder {
  const CreatePlayOrder(this._repository);

  final WalletRepository _repository;

  Future<PlayOrder> call({
    required int packageId,
    required String idempotencyKey,
  }) => _repository.createPlayOrder(
    packageId: packageId,
    idempotencyKey: idempotencyKey,
  );
}
