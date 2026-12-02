import '../entities/coin_package.dart';
import '../repositories/wallet_repository.dart';

/// The coin packs the server offers.
class GetCoinPackages {
  const GetCoinPackages(this._repository);

  final WalletRepository _repository;

  Future<List<CoinPackage>> call() => _repository.packages();
}
