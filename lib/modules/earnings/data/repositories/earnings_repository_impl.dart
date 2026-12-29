import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/earnings_overview.dart';
import '../../domain/entities/earnings_statistics.dart';
import '../../domain/entities/earnings_transaction.dart';
import '../../domain/entities/paged_result.dart';
import '../../domain/entities/payout_account.dart';
import '../../domain/entities/withdrawal.dart';
import '../../domain/repositories/earnings_repository.dart';
import '../datasources/earnings_remote_data_source.dart';
import '../models/earnings_models.dart';

class EarningsRepositoryImpl implements EarningsRepository {
  const EarningsRepositoryImpl(this._remote, this._realtime);

  final EarningsRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<EarningsOverview> overview() => guardApi(() async {
    return EarningsOverviewModel.fromJson(await _remote.overview());
  });

  @override
  Future<EarningsStatistics> statistics() => guardApi(() async {
    return EarningsStatisticsModel.fromJson(await _remote.statistics());
  });

  @override
  Future<EarningsChart> chart({String period = '7d'}) => guardApi(() async {
    return EarningsChartModel.fromJson(await _remote.chart(period));
  });

  @override
  Future<WithdrawalEligibility> eligibility() => guardApi(() async {
    return WithdrawalEligibilityModel.fromJson(await _remote.eligibility());
  });

  @override
  Future<PagedResult<EarningsTransaction>> transactions({
    int page = 1,
    int perPage = 10,
  }) => guardApi(() async {
    final json = await _remote.transactions(page: page, perPage: perPage);
    return nestedPage(json, EarningsTransactionModel.fromJson);
  });

  @override
  Future<PagedResult<WithdrawalRecord>> withdrawals({
    int page = 1,
    int perPage = 10,
  }) => guardApi(() async {
    final json = await _remote.withdrawals(page: page, perPage: perPage);
    return nestedPage(json, WithdrawalRecordModel.fromJson);
  });

  @override
  Future<PayoutAccount?> payoutAccount() => guardApi(() async {
    final data = asMap((await _remote.payoutAccount())['data']);
    final account = data['payout_account'];
    return account is Map ? PayoutAccountModel.fromJson(account) : null;
  });

  @override
  Future<PayoutAccount> savePayoutAccount({
    required String holderName,
    required String bankName,
    required String accountNumber,
    required String ifsc,
  }) => guardApi(() async {
    final json = await _remote.savePayoutAccount(
      holderName: holderName,
      bankName: bankName,
      accountNumber: accountNumber,
      ifsc: ifsc,
    );
    return PayoutAccountModel.fromJson(asMap(json['data'])['payout_account']);
  });

  @override
  Future<WithdrawalRecord> createWithdrawal({
    required String amount,
    required int payoutAccountId,
    required String idempotencyKey,
    WithdrawalFee? shownFee,
  }) => guardApi(() async {
    final json = await _remote.createWithdrawal(
      amount: amount,
      payoutAccountId: payoutAccountId,
      idempotencyKey: idempotencyKey,
      expectedServiceFeeBasisPoints: shownFee != null && shownFee.quoted
          ? shownFee.basisPoints
          : null,
      expectedHandlingCharge: shownFee?.quotedHandlingCharge,
    );
    return WithdrawalRecordModel.fromJson(json['data']);
  });

  @override
  Future<WithdrawalRecord> cancelWithdrawal(int id) => guardApi(() async {
    final json = await _remote.cancelWithdrawal(id);
    return WithdrawalRecordModel.fromJson(json['data']);
  });

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.earnings});
}
