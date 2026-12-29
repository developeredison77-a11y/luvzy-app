import '../entities/earnings_overview.dart';
import '../entities/earnings_statistics.dart';
import '../entities/earnings_transaction.dart';
import '../entities/paged_result.dart';
import '../entities/payout_account.dart';
import '../entities/withdrawal.dart';

/// Paid-host earnings, withdrawals and payout account. Every call answers
/// a forbidden `Failure` for members who are not paid hosts.
abstract interface class EarningsRepository {
  Future<EarningsOverview> overview();

  Future<EarningsStatistics> statistics();

  Future<EarningsChart> chart({String period = '7d'});

  Future<WithdrawalEligibility> eligibility();

  Future<PagedResult<EarningsTransaction>> transactions({
    int page = 1,
    int perPage = 10,
  });

  Future<PagedResult<WithdrawalRecord>> withdrawals({
    int page = 1,
    int perPage = 10,
  });

  /// Null when none was saved yet.
  Future<PayoutAccount?> payoutAccount();

  Future<PayoutAccount> savePayoutAccount({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  });

  Future<WithdrawalRecord> createWithdrawal({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
    WithdrawalFee? shownFee,
  });

  /// Cancels a pending withdrawal request; the answer is the updated record.
  Future<WithdrawalRecord> cancelWithdrawal(int id);

  /// Fires when earnings may have changed (realtime `earnings`).
  Stream<void> watchChanges();
}
