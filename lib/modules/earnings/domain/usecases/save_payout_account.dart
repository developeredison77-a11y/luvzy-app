import '../entities/payout_account.dart';
import '../repositories/earnings_repository.dart';

/// Saves the payout account. New or changed details start unverified. The
/// account number goes to the server and is never kept in the app.
class SavePayoutAccount {
  const SavePayoutAccount(this._repository);

  final EarningsRepository _repository;

  Future<PayoutAccount> call({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  }) => _repository.savePayoutAccount(
    holderName: holderName.trim(),
    bankName: bankName.trim(),
    accountNumber: accountNumber.trim(),
    ifsc: ifsc.trim().toUpperCase(),
  );
}
