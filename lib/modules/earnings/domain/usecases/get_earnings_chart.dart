import '../entities/earnings_statistics.dart';
import '../repositories/earnings_repository.dart';

/// Daily earnings for a period: `7d` (default), `30d` or `month`.
class GetEarningsChart {
  const GetEarningsChart(this._repository);

  final EarningsRepository _repository;

  Future<EarningsChart> call({String period = EarningsChartPeriod.week}) =>
      _repository.chart(period: period);
}
