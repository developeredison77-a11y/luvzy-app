import '../entities/session_change.dart';
import '../repositories/auth_repository.dart';

/// Checks the stored session when the app starts.
class RestoreSession {
  const RestoreSession(this._repository);

  final AuthRepository _repository;

  Future<SessionRestore> call() => _repository.restore();
}
