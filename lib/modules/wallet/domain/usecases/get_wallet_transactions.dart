import '../entities/paged_result.dart';
import '../entities/wallet_transaction.dart';
import '../repositories/wallet_repository.dart';

/// A page of the coin ledger.
class GetWalletTransactions {
  const GetWalletTransactions(this._repository);

  final WalletRepository _repository;

  Future<PagedResult<WalletTransaction>> call({int page = 1}) =>
      _repository.transactions(page: page);
}
