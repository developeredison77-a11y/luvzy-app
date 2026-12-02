import '../entities/earnings_statistics.dart';
import '../repositories/earnings_repository.dart';

/// The last 7 days of earnings.
class GetEarningsChart {
  const GetEarningsChart(this._repository);

  final EarningsRepository _repository;

  Future<EarningsChart> call() => _repository.chart();
}
