import '../../../domain/entities/earnings_overview.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../../../domain/entities/earnings_transaction.dart';
import '../../../domain/entities/payout_account.dart';
import '../../../domain/entities/withdrawal.dart';
import '../bloc/earnings_state.dart';

/// Layout-only content for the earnings loading skeletons: the pages draw
/// their real widgets with these values and a `PageSkeleton` paints them as
/// bones. Nothing here is ever shown as content; it gives text the length
/// real text has (amounts, bank names, dates).
abstract final class EarningsPlaceholders {
  static const payout = PayoutAccount(
    id: 0,
    bankName: 'State Bank of India',
    holderName: 'Aadhya Nair',
    maskedNumber: '••••4821',
    ifsc: 'SBIN0001234',
    verificationStatus: 'verified',
  );

  static const eligibility = WithdrawalEligibility(
    eligible: true,
    minimum: '500',
    withdrawable: '1240.50',
  );

  /// The earnings page's summary: a withdrawable balance with a payout
  /// account, three metrics and a week of bars.
  static const data = EarningsData(
    overview: EarningsOverview(
      withdrawableBalance: '1240.50',
      lifetimeEarnings: '15820',
      totalWithdrawn: '14580',
      canWithdraw: true,
    ),
    statistics: EarningsStatistics(
      today: EarningsMetric(amount: '240', growth: 12.5),
      thisWeek: EarningsMetric(amount: '1560', growth: 8),
      thisMonth: EarningsMetric(amount: '6420', growth: 21),
    ),
    chart: EarningsChart(
      points: [
        ChartPoint(date: '2026-12-10', label: 'Dec 10', amount: 120),
        ChartPoint(date: '2026-12-11', label: 'Dec 11', amount: 240),
        ChartPoint(date: '2026-12-12', label: 'Dec 12', amount: 180),
        ChartPoint(date: '2026-12-13', label: 'Dec 13', amount: 360),
        ChartPoint(date: '2026-12-14', label: 'Dec 14', amount: 300),
        ChartPoint(date: '2026-12-15', label: 'Dec 15', amount: 420),
        ChartPoint(date: '2026-12-16', label: 'Dec 16', amount: 240),
      ],
      total: '1860',
    ),
    eligibility: eligibility,
    payout: payout,
  );

  /// [count] earnings, alternating call kinds.
  static List<EarningsTransaction> transactions(int count) => [
    for (var i = 0; i < count; i++)
      EarningsTransaction(
        id: 'placeholder-$i',
        type: i.isEven ? 'video' : 'audio',
        amountPaise: 24000 + i * 1200,
        date: DateTime(2026, 12, 16 - i),
      ),
  ];

  /// [count] withdrawal requests.
  static List<WithdrawalRecord> withdrawals(int count) => [
    for (var i = 0; i < count; i++)
      WithdrawalRecord(
        id: -(i + 1),
        reference: 'placeholder-$i',
        amount: '1500',
        status: 'pending',
        bankName: 'State Bank of India',
        maskedAccount: '••••4821',
      ),
  ];
}
