import '../../../../core/utils/json_read.dart';
import '../../domain/entities/referral_summary.dart';

/// Maps `/referrals` JSON to domain entities.
abstract final class ReferralsModels {
  static ReferralQr qr(Object? json) {
    final map = asMap(json);
    return ReferralQr(
      size: asInt(map['size']),
      rows: asList(map['rows']).map((row) => asString(row)).toList(),
    );
  }

  static ReferredFriend friend(Object? json) {
    final map = asMap(json);
    return ReferredFriend(
      id: asInt(map['id']),
      name: asString(map['name']),
      joinedAt: asDate(map['joined_at']),
      spentMinor: asInt(map['spent_minor']),
      progressPercent: asInt(map['progress_percent']).clamp(0, 100),
      status: ReferralStatus.fromWire(map['status']),
    );
  }

  static ReferralRewardEntry reward(Object? json) {
    final map = asMap(json);
    return ReferralRewardEntry(
      id: asInt(map['id']),
      referralId: asInt(map['referral_id']),
      name: asString(map['name']),
      coins: asInt(map['coins']),
      status: asString(map['status']),
      at: asDate(map['at']),
    );
  }

  static ReferralSummary summary(Map<String, Object?> response) {
    final program = asMap(response['program']);
    final totals = asMap(response['totals']);
    final friends = asMap(response['referrals']);
    return ReferralSummary(
      code: asString(response['code']),
      shareUrl: asString(response['share_url']),
      qr: qr(response['qr']),
      thresholdMinor: asInt(program['threshold_minor'], 50000),
      rewardCoins: asInt(program['reward_coins'], 500),
      invited: asInt(totals['invited']),
      qualified: asInt(totals['qualified']),
      coinsEarned: asInt(totals['coins_earned']),
      items: asList(
        friends['data'],
      ).whereType<Map>().map(friend).toList(growable: false),
      currentPage: asInt(friends['current_page'], 1),
      lastPage: asInt(friends['last_page'], 1),
      total: asIntOrNull(friends['total']),
      rewards: asList(
        response['rewards'],
      ).whereType<Map>().map(reward).toList(growable: false),
    );
  }
}
