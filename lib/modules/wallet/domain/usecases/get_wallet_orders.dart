import '../entities/coin_order.dart';
import '../entities/paged_result.dart';
import '../repositories/wallet_repository.dart';

/// A page of the member's coin purchases (`GET /wallet/orders`).
class GetWalletOrders {
  const GetWalletOrders(this._repository);

  final WalletRepository _repository;

  Future<PagedResult<CoinOrder>> call({int page = 1}) =>
      _repository.orders(page: page);
}
