import '../../../../core/api/api_support.dart';
import '../../../../core/api/dio_api_client.dart';

/// `/host/earnings/*`, `/host/withdrawals*`, `/host/payout-account`. The
/// server marks these answers private/no-store; the client keeps none of
/// them on disk.
class EarningsRemoteDataSource {
  const EarningsRemoteDataSource(this._api);

  final DioApiClient _api;

  Future<Map<String, Object?>> overview() =>
      _api.get(ApiSupport.earningsOverview);

  Future<Map<String, Object?>> statistics() =>
      _api.get(ApiSupport.earningsStatistics);

  Future<Map<String, Object?>> chart(String period) =>
      _api.get(ApiSupport.earningsChart, query: {'period': period});

  Future<Map<String, Object?>> eligibility() =>
      _api.get(ApiSupport.withdrawalEligibility);

  Future<Map<String, Object?>> transactions({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.earningsTransactions,
    query: {'page': page, 'per_page': perPage, 'group': 'call'},
  );

  Future<Map<String, Object?>> withdrawals({
    required int page,
    required int perPage,
  }) => _api.get(
    ApiSupport.withdrawals,
    query: {'page': page, 'per_page': perPage},
  );

  Future<Map<String, Object?>> payoutAccount() =>
      _api.get(ApiSupport.payoutAccount);

  /// `POST /host/payout-account` (6 a minute). The full account number is
  /// in the body only; the client's logger redacts it.
  Future<Map<String, Object?>> savePayoutAccount({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  }) => _api.post(
    ApiSupport.payoutAccount,
    body: {
      'account_holder_name': holderName,
      'bank_name': bankName,
      'account_number': accountNumber,
      'ifsc_code': ifsc,
    },
  );

  /// `POST /host/withdrawals` (6 a minute). The `expected_*` fields carry
  /// the fee the host was shown; the server refuses (422) if it changed.
  Future<Map<String, Object?>> createWithdrawal({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
    int? expectedServiceFeeBasisPoints,
    Object? expectedHandlingCharge,
  }) => _api.post(
    ApiSupport.withdrawals,
    body: {
      'amount': amount,
      'payout_account_id': payoutAccountId,
      'idempotency_key': idempotencyKey,
      'expected_service_fee_basis_points': ?expectedServiceFeeBasisPoints,
      'expected_handling_charge': ?expectedHandlingCharge,
    },
  );

  /// `POST /host/withdrawals/{id}/cancel` (10 a minute; no body). Only a
  /// pending request can be cancelled.
  Future<Map<String, Object?>> cancelWithdrawal(int id) =>
      _api.post(ApiSupport.withdrawalCancel(id));
}
