import '../entities/earnings_transaction.dart';
import '../entities/paged_result.dart';
import '../repositories/earnings_repository.dart';

/// A page of the host's earnings.
class GetEarningsTransactions {
  const GetEarningsTransactions(this._repository);

  final EarningsRepository _repository;

  Future<PagedResult<EarningsTransaction>> call({int page = 1}) =>
      _repository.transactions(page: page);
}
