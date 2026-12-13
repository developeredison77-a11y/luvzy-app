import '../entities/earnings_statistics.dart';
import '../repositories/earnings_repository.dart';

/// Daily earnings for the last 7 days.
class GetEarningsChart {
  const GetEarningsChart(this._repository);

  final EarningsRepository _repository;

  Future<EarningsChart> call() => _repository.chart();
}
