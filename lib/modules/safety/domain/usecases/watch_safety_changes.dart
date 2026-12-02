import '../repositories/safety_repository.dart';

/// Fires when the blocked list may have changed.
class WatchSafetyChanges {
  const WatchSafetyChanges(this._repository);

  final SafetyRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
