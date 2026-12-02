import '../entities/wallet_summary.dart';
import '../repositories/wallet_repository.dart';

/// The coin balance and the payments state. Other modules (header, calls,
/// spotlight) read the balance with this.
class GetWalletSummary {
  const GetWalletSummary(this._repository);

  final WalletRepository _repository;

  Future<WalletSummary> call() => _repository.wallet();
}
