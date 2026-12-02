import '../entities/coin_order.dart';
import '../repositories/wallet_repository.dart';

/// One coin order, to follow a payment that is still being confirmed.
class GetCoinOrder {
  const GetCoinOrder(this._repository);

  final WalletRepository _repository;

  Future<CoinOrder> call(int orderId) => _repository.order(orderId);
}
