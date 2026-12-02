import '../entities/payout_account.dart';
import '../repositories/earnings_repository.dart';

/// The saved payout account (masked), or null.
class GetPayoutAccount {
  const GetPayoutAccount(this._repository);

  final EarningsRepository _repository;

  Future<PayoutAccount?> call() => _repository.payoutAccount();
}
