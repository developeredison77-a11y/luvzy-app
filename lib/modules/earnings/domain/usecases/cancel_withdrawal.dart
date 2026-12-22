import '../entities/withdrawal.dart';
import '../repositories/earnings_repository.dart';

/// Cancels the host's own pending withdrawal request. The server releases the
/// held amount and answers the updated record; any other status is refused.
class CancelWithdrawal {
  const CancelWithdrawal(this._repository);

  final EarningsRepository _repository;

  Future<WithdrawalRecord> call(int id) => _repository.cancelWithdrawal(id);
}
