import '../entities/account.dart';
import '../repositories/auth_repository.dart';

/// Reads the account again so the auth gate re-checks it (for example after
/// the Host Terms were accepted or the account changed elsewhere).
class RefreshSession {
  const RefreshSession(this._repository);

  final AuthRepository _repository;

  Future<Account> call() => _repository.refreshSession();
}
