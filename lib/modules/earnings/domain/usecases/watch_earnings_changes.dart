import '../repositories/earnings_repository.dart';

/// Live earnings updates: fires when earnings, withdrawals or the balance
/// may have changed (realtime `earnings`).
class WatchEarningsChanges {
  const WatchEarningsChanges(this._repository);

  final EarningsRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
