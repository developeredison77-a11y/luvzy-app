import 'package:equatable/equatable.dart';

/// One period of the earnings summary.
class EarningsMetric extends Equatable {
  const EarningsMetric({this.amount, this.growth, this.available = true});

  final String? amount;

  /// Percent change against the previous period, when the server has one.
  final double? growth;
  final bool available;

  @override
  List<Object?> get props => [amount, growth, available];
}

class EarningsStatistics extends Equatable {
  const EarningsStatistics({
    this.today = const EarningsMetric(),
    this.thisWeek = const EarningsMetric(),
    this.thisMonth = const EarningsMetric(),
  });

  final EarningsMetric today;
  final EarningsMetric thisWeek;
  final EarningsMetric thisMonth;

  @override
  List<Object?> get props => [today, thisWeek, thisMonth];
}

class ChartPoint extends Equatable {
  const ChartPoint({required this.date, required this.label, this.amount});

  final String date;
  final String label;
  final double? amount;

  @override
  List<Object?> get props => [date, label, amount];
}

/// The chart periods the server accepts (`period` on the chart request).
abstract final class EarningsChartPeriod {
  static const week = '7d';
  static const days30 = '30d';
  static const month = 'month';
  static const all = [week, days30, month];
}

/// The earnings chart (`GET /host/earnings/chart`), 7 days by default.
class EarningsChart extends Equatable {
  const EarningsChart({this.points = const [], this.total});

  final List<ChartPoint> points;
  final String? total;

  @override
  List<Object?> get props => [points, total];
}
