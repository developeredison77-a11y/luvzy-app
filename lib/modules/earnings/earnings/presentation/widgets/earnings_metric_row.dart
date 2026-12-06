import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../format/rupee_format.dart';

/// Today, this week and this month as full-width rows (the website's stat
/// stack): a calendar icon, the label and amount, and the growth on the
/// right. Rows grow with the text size, so nothing is cut off.
class EarningsMetricRow extends StatelessWidget {
  const EarningsMetricRow({required this.statistics, super.key});

  final EarningsStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final cards = [
      _MetricCard(label: l10n.earningsSummaryToday, metric: statistics.today),
      _MetricCard(
        label: l10n.earningsSummaryThisWeek,
        metric: statistics.thisWeek,
      ),
      _MetricCard(
        label: l10n.earningsSummaryThisMonth,
        metric: statistics.thisMonth,
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          cards[i],
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.metric});

  final String label;
  final EarningsMetric metric;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final locale = appText.localeName;
    final growth = metric.growth;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Palette.purple.withValues(alpha: .18),
              shape: BoxShape.circle,
            ),
            child: const Padding(
              padding: EdgeInsets.all(9),
              child: Icon(
                Icons.calendar_month_outlined,
                size: 18,
                color: Palette.violet,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Styles.quicksand12.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: 2),
                Text(
                  metric.available ? formatRupees(locale, metric.amount) : '—',
                  style: Styles.quicksand15Bold.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            growth == null
                ? '—'
                : '${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(growth.abs() < 10 ? 1 : 0)}%',
            style: Styles.quicksand12Bold.copyWith(
              color: growth == null
                  ? colors.textDim
                  : growth >= 0
                  ? Palette.good
                  : Palette.danger,
            ),
          ),
        ],
      ),
    );
  }
}
