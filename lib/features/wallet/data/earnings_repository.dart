import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'earnings_models.dart';

final earningsRepositoryProvider = Provider<EarningsRepository>(
  (ref) => EarningsRepository(ref.watch(customerApiProvider)),
);

/// Paid-host earnings (`/host/earnings/*`, `/host/withdrawals`,
/// `/host/payout-account`). Every call answers 403 for members who are not
/// paid hosts.
class EarningsRepository {
  const EarningsRepository(this._api);
  final CustomerApi _api;

  Future<EarningsOverview> overview() async =>
      EarningsOverview.fromJson(await _api.get('/host/earnings/overview'));

  Future<EarningsStatistics> statistics() async =>
      EarningsStatistics.fromJson(await _api.get('/host/earnings/statistics'));

  Future<EarningsChart> chart({String period = '7d'}) async =>
      EarningsChart.fromJson(
        await _api.get('/host/earnings/chart', query: {'period': period}),
      );

  Future<WithdrawalEligibility> eligibility() async =>
      WithdrawalEligibility.fromJson(
        await _api.get('/host/withdrawals/eligibility'),
      );

  /// The transactions endpoint nests its paginator under `data`.
  Future<PagedList<EarningsTransaction>> transactions({
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _api.get(
      '/host/earnings/transactions',
      query: {'page': page, 'per_page': perPage},
    );
    final data = asMap(response['data']);
    return PagedList(
      items: asList(data['data'])
          .whereType<Map>()
          .map(
            (e) => EarningsTransaction.fromJson(Map<String, Object?>.from(e)),
          )
          .toList(),
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
    );
  }

  Future<PagedList<WithdrawalRecord>> withdrawals({
    int page = 1,
    int perPage = 10,
  }) async {
    final response = await _api.get(
      '/host/withdrawals',
      query: {'page': page, 'per_page': perPage},
    );
    final data = asMap(response['data']);
    return PagedList(
      items: asList(data['data']).map(WithdrawalRecord.fromJson).toList(),
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
    );
  }

  Future<PayoutAccount?> payoutAccount() async {
    final data = asMap((await _api.get('/host/payout-account'))['data']);
    final account = data['payout_account'];
    return account is Map ? PayoutAccount.fromJson(account) : null;
  }

  Future<PayoutAccount> savePayoutAccount({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  }) async {
    final response = await _api.post(
      '/host/payout-account',
      body: {
        'account_holder_name': holderName,
        'bank_name': bankName,
        'account_number': accountNumber,
        'ifsc_code': ifsc,
      },
    );
    return PayoutAccount.fromJson(asMap(response['data'])['payout_account']);
  }

  Future<WithdrawalRecord> createWithdrawal({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/host/withdrawals',
      body: {
        'amount': amount,
        'payout_account_id': payoutAccountId,
        'idempotency_key': idempotencyKey,
      },
    );
    return WithdrawalRecord.fromJson(response['data']);
  }
}
