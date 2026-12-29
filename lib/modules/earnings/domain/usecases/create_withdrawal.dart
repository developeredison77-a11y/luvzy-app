import '../entities/withdrawal.dart';
import '../repositories/earnings_repository.dart';

/// Requests a withdrawal of [amount] (the member's own rupee string; the
/// server checks it against its limits). A retry with the same
/// [idempotencyKey] never creates a second payout.
class CreateWithdrawal {
  const CreateWithdrawal(this._repository);

  final EarningsRepository _repository;

  Future<WithdrawalRecord> call({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
    WithdrawalFee? shownFee,
  }) => _repository.createWithdrawal(
    amount: amount,
    payoutAccountId: payoutAccountId,
    idempotencyKey: idempotencyKey,
    shownFee: shownFee,
  );
}
