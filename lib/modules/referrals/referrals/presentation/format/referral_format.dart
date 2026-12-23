import '../../../../../core/text/text.dart';
import '../../../../earnings/earnings/presentation/format/rupee_format.dart';
import '../../../domain/entities/referral_summary.dart';

/// An amount in paise as rupees ("₹500"), in the page's language.
String referralMoney(int minor) =>
    formatRupees(appText.localeName, minor / 100);

/// "Spent ₹200 of ₹500". Only the amount the member's friend has spent; the
/// server caps [spentMinor] at the target.
String referralSpentLabel(int spentMinor, int thresholdMinor) => appText
    .referralsSpent(referralMoney(spentMinor), referralMoney(thresholdMinor));

/// The name of [status] for a status chip.
String referralStatusLabel(ReferralStatus status) {
  final l10n = appText;
  return switch (status) {
    ReferralStatus.inProgress => l10n.referralsStatusInProgress,
    ReferralStatus.rewardEarned => l10n.referralsStatusRewardEarned,
    ReferralStatus.underReview => l10n.referralsStatusUnderReview,
    ReferralStatus.notEligible => l10n.referralsStatusNotEligible,
    ReferralStatus.reversed => l10n.referralsStatusReversed,
  };
}

/// The reward row status, using the same names as the friend statuses.
/// 'voided' is a reward our team did not approve.
String referralRewardStatusLabel(String status) {
  final l10n = appText;
  return switch (status) {
    'credited' => l10n.referralsStatusRewardEarned,
    'pending_review' => l10n.referralsStatusUnderReview,
    'voided' => l10n.referralsStatusNotEligible,
    'reversed' => l10n.referralsStatusReversed,
    _ => status,
  };
}
