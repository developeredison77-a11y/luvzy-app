import 'package:equatable/equatable.dart';

import '../../../../core/pagination/paged.dart';

/// Where one invited friend stands. Unknown server values read as
/// [inProgress].
enum ReferralStatus {
  inProgress('in_progress'),
  rewardEarned('reward_earned'),
  underReview('under_review'),
  notEligible('not_eligible'),
  reversed('reversed');

  const ReferralStatus(this.wireName);

  final String wireName;

  static ReferralStatus fromWire(Object? name) {
    for (final status in values) {
      if (status.wireName == name) return status;
    }
    return inProgress;
  }
}

/// The invite link as a QR matrix. `rows` hold '1' for a dark module and '0'
/// for a light one, without a quiet zone (the painter adds it).
class ReferralQr extends Equatable {
  const ReferralQr({required this.size, required this.rows});

  final int size;
  final List<String> rows;

  /// Whether the matrix is square and made of '0'/'1' only.
  bool get isValid =>
      size > 0 &&
      rows.length == size &&
      rows.every((row) => row.length == size);

  @override
  List<Object?> get props => [size, rows];
}

/// One friend who joined with the member's code.
class ReferredFriend extends Equatable {
  const ReferredFriend({
    required this.id,
    required this.name,
    required this.spentMinor,
    required this.progressPercent,
    required this.status,
    this.joinedAt,
  });

  final int id;

  /// First name and last initial, as the server masks it.
  final String name;
  final DateTime? joinedAt;

  /// Paise toward the target, never above it.
  final int spentMinor;

  /// 0-100.
  final int progressPercent;
  final ReferralStatus status;

  @override
  List<Object?> get props => [
    id,
    name,
    joinedAt,
    spentMinor,
    progressPercent,
    status,
  ];
}

/// One reward line.
class ReferralRewardEntry extends Equatable {
  const ReferralRewardEntry({
    required this.id,
    required this.referralId,
    required this.name,
    required this.coins,
    required this.status,
    this.at,
  });

  final int id;
  final int referralId;
  final String name;
  final int coins;

  /// Server status: `credited`, `pending_review`, `voided` or `reversed`.
  final String status;
  final DateTime? at;

  @override
  List<Object?> get props => [id, referralId, name, coins, status, at];
}

/// The member's referral page as the server sends it, with one page of
/// friends.
class ReferralSummary extends Equatable implements Paged<ReferredFriend> {
  const ReferralSummary({
    required this.code,
    required this.shareUrl,
    required this.qr,
    required this.thresholdMinor,
    required this.rewardCoins,
    required this.invited,
    required this.qualified,
    required this.coinsEarned,
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.rewards,
    this.total,
  });

  final String code;
  final String shareUrl;
  final ReferralQr qr;

  /// Paise a friend spends to earn the reward.
  final int thresholdMinor;
  final int rewardCoins;
  final int invited;
  final int qualified;
  final int coinsEarned;
  final List<ReferralRewardEntry> rewards;

  @override
  final List<ReferredFriend> items;
  @override
  final int currentPage;
  @override
  final int lastPage;
  @override
  final int? total;

  @override
  List<Object?> get props => [
    code,
    shareUrl,
    qr,
    thresholdMinor,
    rewardCoins,
    invited,
    qualified,
    coinsEarned,
    rewards,
    items,
    currentPage,
    lastPage,
    total,
  ];
}
