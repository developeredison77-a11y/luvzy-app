import '../entities/earnings_overview.dart';
import '../repositories/earnings_repository.dart';

/// The host's balances (server amounts). Home and the header read it too.
class GetEarningsOverview {
  const GetEarningsOverview(this._repository);

  final EarningsRepository _repository;

  Future<EarningsOverview> call() => _repository.overview();
}
