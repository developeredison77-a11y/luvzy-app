import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../format/rupee_format.dart';

/// The last days of earnings as bars. Bar heights are relative to the
/// largest day (display only); amounts are the server's.
class EarningsChartCard extends StatelessWidget {
  const EarningsChartCard({required this.chart, super.key});

  final EarningsChart chart;

  @override
  Widget build(BuildContext context) {
    final l10n = appText;
    final colors = AppColors.of(context);
    final locale = l10n.localeName;
    final points = chart.points;
    final peak = points.fold<double>(
      0,
      (peak, point) => (point.amount ?? 0) > peak ? point.amount ?? 0 : peak,
    );
    final title = l10n.earningsChartTitle(formatRupees(locale, chart.total));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Styles.quicksand14Bold.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(height: 18),
          if (points.isEmpty)
            Text(
              l10n.earningsChartEmpty,
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            )
          else
            SizedBox(
              height: 120,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final point in points)
                    Expanded(
                      child: Semantics(
                        label:
                            '${_label(locale, point)}: ${formatRupees(locale, point.amount ?? 0)}',
                        child: ExcludeSemantics(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  formatCompact(locale, point.amount ?? 0),
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: Styles.quicksand10.copyWith(
                                    color: colors.textDim,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  height: peak > 0
                                      ? ((point.amount ?? 0) / peak * 70).clamp(
                                          2,
                                          70,
                                        )
                                      : 2,
                                  decoration: BoxDecoration(
                                    gradient: Palette.gradient,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _label(locale, point),
                                  maxLines: 1,
                                  overflow: TextOverflow.clip,
                                  style: Styles.quicksand10.copyWith(
                                    color: colors.textDim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The day in the page's language; the server's label when the date is
  /// not readable.
  static String _label(String locale, ChartPoint point) {
    final date = DateTime.tryParse(point.date);
    return date == null ? point.label : formatChartDay(locale, date);
  }
}
