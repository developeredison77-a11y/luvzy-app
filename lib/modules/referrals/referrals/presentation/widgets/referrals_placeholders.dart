import '../../../domain/entities/referral_summary.dart';

/// Layout-only content for the referrals loading skeleton: the page draws its
/// real widgets with these and a `PageSkeleton` paints them as bones. Nothing
/// here is shown as content.
abstract final class ReferralsPlaceholders {
  static const _names = ['Rahul V.', 'Arjun K.', 'Vikram S.', 'Karan M.'];

  static const summary = ReferralSummary(
    code: '7K3M9QXD',
    shareUrl: 'https://luvzy.example/register?ref=7K3M9QXD',
    qr: ReferralQr(size: 0, rows: []),
    thresholdMinor: 50000,
    rewardCoins: 500,
    invited: 3,
    qualified: 1,
    coinsEarned: 500,
    items: [],
    currentPage: 1,
    lastPage: 1,
    rewards: [],
  );

  static ReferredFriend friend(int index) => ReferredFriend(
    id: -(index + 1),
    name: _names[index % _names.length],
    spentMinor: 20000,
    progressPercent: 40,
    status: ReferralStatus.inProgress,
  );
}
