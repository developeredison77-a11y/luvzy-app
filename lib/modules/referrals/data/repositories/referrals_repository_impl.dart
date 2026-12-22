import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../domain/entities/referral_summary.dart';
import '../../domain/repositories/referrals_repository.dart';
import '../datasources/referrals_remote_data_source.dart';
import '../models/referrals_models.dart';

class ReferralsRepositoryImpl implements ReferralsRepository {
  const ReferralsRepositoryImpl(this._remote, this._realtime);

  final ReferralsRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<ReferralSummary> summary({int page = 1}) => guardApi(
    () async => ReferralsModels.summary(await _remote.summary(page: page)),
  );

  /// Progress comes with `referrals`; a reward credit or reversal also
  /// changes `wallet`.
  @override
  Stream<void> watchChanges() => _realtime.changesOf(const {
    RealtimeResource.referrals,
    RealtimeResource.wallet,
  });
}
