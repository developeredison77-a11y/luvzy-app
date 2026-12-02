import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../format/rupee_format.dart';

/// Today, this week and this month side by side (stacked on narrow
/// screens or large text so no label is cut off).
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
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 330 ||
            MediaQuery.textScalerOf(context).scale(14) > 20;
        if (stacked) {
          return Column(
            children: [
              for (final card in cards)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(child: cards[i]),
              ],
            ],
          ),
        );
      },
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
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              metric.available ? formatRupees(locale, metric.amount) : '—',
              style: Styles.quicksand15Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Styles.quicksand11.copyWith(color: colors.textMuted),
          ),
          if (growth != null)
            Text(
              '${growth >= 0 ? '+' : ''}${growth.toStringAsFixed(growth.abs() < 10 ? 1 : 0)}%',
              style: Styles.quicksand11.copyWith(
                color: growth >= 0 ? Palette.good : Palette.danger,
              ),
            ),
        ],
      ),
    );
  }
}
