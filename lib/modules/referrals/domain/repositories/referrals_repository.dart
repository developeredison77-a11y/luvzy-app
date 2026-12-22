import '../entities/referral_summary.dart';

/// The boy's referral page. Every method throws `Failure` on error; a member
/// who is not a boy gets a forbidden failure.
abstract class ReferralsRepository {
  Future<ReferralSummary> summary({int page = 1});

  /// Fires when the server says referrals or the wallet changed, or after a
  /// socket reconnect.
  Stream<void> watchChanges();
}
