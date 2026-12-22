import '../core/fake_http_adapter.dart';

/// One friend row as `GET /referrals` sends it.
Map<String, Object?> referralFriendJson(
  int id, {
  int spentMinor = 20000,
  int percent = 40,
  String status = 'in_progress',
}) => {
  'id': id,
  'name': 'Friend $id K.',
  'joined_at': '2026-12-10T10:00:00+05:30',
  'spent_minor': spentMinor,
  'progress_percent': percent,
  'status': status,
};

/// A 5x5 matrix with a dark centre cross.
const referralQrJson = {
  'size': 5,
  'rows': ['00100', '00100', '11111', '00100', '00100'],
};

/// The whole `GET /referrals` answer for [total] friends, [per] a page.
Map<String, Object?> referralSummaryJson({
  int page = 1,
  int total = 3,
  int per = 20,
  String code = '7K3M9QXD',
  List<Map<String, Object?>>? friends,
  List<Map<String, Object?>> rewards = const [],
  int qualified = 1,
  int coinsEarned = 500,
}) {
  final last = (total / per).ceil().clamp(1, 1 << 30);
  return {
    'code': code,
    'share_url': 'https://luvzy.test/register?ref=$code',
    'qr': referralQrJson,
    'program': {
      'threshold_minor': 50000,
      'reward_coins': 500,
      'currency': 'INR',
    },
    'totals': {
      'invited': total,
      'qualified': qualified,
      'coins_earned': coinsEarned,
    },
    'referrals': {
      'data':
          friends ??
          [
            for (final id in [
              for (var id = total; id >= 1; id--) id,
            ].skip((page - 1) * per).take(per))
              referralFriendJson(id),
          ],
      'current_page': page,
      'last_page': last,
      'per_page': per,
      'total': total,
    },
    'rewards': rewards,
  };
}

/// Serves [referralSummaryJson] for the requested page.
FakeHandler referralPages(int Function() total, {int per = 20}) => (request) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  return FakeResponse.json(
    200,
    referralSummaryJson(page: page, total: total(), per: per),
  );
};
