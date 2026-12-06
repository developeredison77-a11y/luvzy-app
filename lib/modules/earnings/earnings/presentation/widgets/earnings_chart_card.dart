import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/text/text.dart';
import '../../../../../shared/style/app_colors.dart';
import '../../../../../shared/style/palette.dart';
import '../../../../../shared/style/text_styles.dart';
import '../../../../../shared/widgets/app_card.dart';
import '../../../domain/entities/earnings_statistics.dart';
import '../format/rupee_format.dart';

/// The website's Earnings overview: a period switch (last 7 days, last 30
/// days, this month), then daily bars over a rupee axis with grid lines and
/// the best day highlighted, and the period's total. Bar heights are
/// relative to the best day (display only); amounts are the server's.
class EarningsChartCard extends StatelessWidget {
  const EarningsChartCard({
    required this.chart,
    required this.period,
    required this.onPeriodChanged,
    super.key,
  });

  final EarningsChart chart;

  /// The [EarningsChartPeriod] that [chart] covers.
  final String period;
  final ValueChanged<String> onPeriodChanged;

  static const _plotHeight = 180.0;
  static const _gridLines = 6;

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
    final periods = [
      (EarningsChartPeriod.week, l10n.earningsChartPeriodWeek),
      (EarningsChartPeriod.days30, l10n.earningsChartPeriod30Days),
      (EarningsChartPeriod.month, l10n.earningsChartPeriodMonth),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                size: 22,
                color: Palette.violet,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    l10n.earningsChartOverviewTitle,
                    style: Styles.quicksand15Bold.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // One row of equal segments, like the website's period buttons.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < periods.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _PeriodButton(
                      key: ValueKey('earnings-period-${periods[i].$1}'),
                      label: periods[i].$2,
                      selected: period == periods[i].$1,
                      onTap: () => onPeriodChanged(periods[i].$1),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (points.isEmpty)
            Text(
              l10n.earningsChartEmpty,
              style: Styles.quicksand12.copyWith(color: colors.textMuted),
            )
          else
            _plot(context, locale, points, peak),
          const SizedBox(height: 12),
          Text(
            l10n.earningsChartCaption(formatRupees(locale, chart.total)),
            style: Styles.quicksand12.copyWith(color: colors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _plot(
    BuildContext context,
    String locale,
    List<ChartPoint> points,
    double peak,
  ) {
    final colors = AppColors.of(context);
    final axisStyle = Styles.quicksand10.copyWith(color: colors.textDim);
    // A rounded axis (steps of 1, 2, 2.5 or 5 x 10^n) so small amounts get
    // readable labels; the bars are drawn against its top.
    final step = peak > 0 ? _niceStep(peak / _gridLines) : 0.0;
    final top = step * _gridLines;
    // Every day gets a bar; long periods label about every fifth day.
    final labelEvery = points.length <= 7 ? 1 : (points.length / 6).ceil();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The rupee axis: the best day at the top, zero at the bottom.
        SizedBox(
          height: _plotHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var line = _gridLines; line >= 0; line--)
                Text(
                  top > 0
                      ? _axisLabel(locale, step * line, step)
                      : line == 0
                      ? '₹0'
                      : '—',
                  style: axisStyle,
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            children: [
              SizedBox(
                height: _plotHeight,
                child: Stack(
                  children: [
                    // Grid lines, aligned with the axis labels.
                    Positioned.fill(
                      top: 6,
                      bottom: 6,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var line = 0; line <= _gridLines; line++)
                            Container(height: 1, color: colors.divider),
                        ],
                      ),
                    ),
                    Positioned.fill(
                      top: 6,
                      bottom: 6,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final point in points)
                            Expanded(
                              child: Semantics(
                                label:
                                    '${_label(locale, point)}: ${formatRupees(locale, point.amount ?? 0)}',
                                child: _Bar(
                                  fraction: top > 0
                                      ? (point.amount ?? 0) / top
                                      : 0,
                                  best: peak > 0 && (point.amount ?? 0) == peak,
                                  gap: points.length > 10 ? 1.5 : 4,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 0; i < points.length; i++)
                      Expanded(
                        child: i % labelEvery == 0
                            ? SizedBox(
                                height: 14,
                                // A label may be wider than its day's slot.
                                child: OverflowBox(
                                  minWidth: 0,
                                  maxWidth: 64,
                                  child: Text(
                                    _label(locale, points[i]),
                                    maxLines: 1,
                                    softWrap: false,
                                    textAlign: TextAlign.center,
                                    style: axisStyle,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static double _niceStep(double raw) {
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor());
    for (final factor in const [1.0, 2.0, 2.5, 5.0, 10.0]) {
      final step = factor * magnitude;
      if (step >= raw) return step.toDouble();
    }
    return 10.0 * magnitude;
  }

  /// Whole rupees compact ("1.5K"); steps under ₹1 keep their decimals.
  static String _axisLabel(String locale, double value, double step) {
    if (step >= 1) return '₹${formatCompact(locale, value)}';
    final rounded = double.parse(value.toStringAsFixed(2));
    return '₹${rounded == rounded.roundToDouble() ? rounded.toInt() : rounded}';
  }

  /// The day in the page's language; the server's label when the date is
  /// not readable.
  static String _label(String locale, ChartPoint point) {
    final date = DateTime.tryParse(point.date);
    return date == null ? point.label : formatChartDay(locale, date);
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction, required this.best, required this.gap});

  final double fraction;
  final bool best;
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: gap),
    child: FractionallySizedBox(
      heightFactor: fraction.clamp(0.0, 1.0),
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: best
              ? Palette.gradient
              : LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Palette.violet.withValues(alpha: .75),
                    Palette.purple.withValues(alpha: .45),
                  ],
                ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ),
    ),
  );
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? Palette.purple : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: selected ? Palette.purple : colors.divider),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selected ? null : onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Styles.quicksand12Bold.copyWith(
                    color: selected ? Palette.white : colors.textMuted,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
