import '../entities/paged_result.dart';
import '../entities/withdrawal.dart';
import '../repositories/earnings_repository.dart';

/// A page of the host's withdrawal requests.
class GetWithdrawals {
  const GetWithdrawals(this._repository);

  final EarningsRepository _repository;

  Future<PagedResult<WithdrawalRecord>> call({int page = 1}) =>
      _repository.withdrawals(page: page);
}
