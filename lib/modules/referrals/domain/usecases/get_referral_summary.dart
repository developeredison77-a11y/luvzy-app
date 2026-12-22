import '../entities/referral_summary.dart';
import '../repositories/referrals_repository.dart';

/// The referral code, totals and a page of invited friends.
class GetReferralSummary {
  const GetReferralSummary(this._repository);

  final ReferralsRepository _repository;

  Future<ReferralSummary> call({int page = 1}) =>
      _repository.summary(page: page);
}
