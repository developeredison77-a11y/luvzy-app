import '../entities/session_change.dart';
import '../repositories/auth_repository.dart';

/// Session events for the auth gate.
class WatchSessionChanges {
  const WatchSessionChanges(this._repository);

  final AuthRepository _repository;

  Stream<SessionChange> call() => _repository.sessionChanges;
}

/// Fires when the server says the account changed.
class WatchAccountChanges {
  const WatchAccountChanges(this._repository);

  final AuthRepository _repository;

  Stream<void> call() => _repository.watchAccountChanges();
}
