import '../entities/earnings_statistics.dart';
import '../repositories/earnings_repository.dart';

/// Earnings of today, this week and this month.
class GetEarningsStatistics {
  const GetEarningsStatistics(this._repository);

  final EarningsRepository _repository;

  Future<EarningsStatistics> call() => _repository.statistics();
}
