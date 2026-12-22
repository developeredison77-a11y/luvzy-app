import '../repositories/referrals_repository.dart';

/// Fires when referral progress or rewards may have changed.
class WatchReferralChanges {
  const WatchReferralChanges(this._repository);

  final ReferralsRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
