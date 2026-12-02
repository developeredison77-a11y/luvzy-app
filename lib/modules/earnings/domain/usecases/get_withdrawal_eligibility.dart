import '../entities/withdrawal.dart';
import '../repositories/earnings_repository.dart';

/// Whether the host may withdraw now (the server decides).
class GetWithdrawalEligibility {
  const GetWithdrawalEligibility(this._repository);

  final EarningsRepository _repository;

  Future<WithdrawalEligibility> call() => _repository.eligibility();
}
