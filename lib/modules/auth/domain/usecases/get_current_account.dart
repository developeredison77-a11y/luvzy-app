import '../entities/account.dart';
import '../repositories/auth_repository.dart';

/// The signed-in member's account: id, role, verification status and Host
/// Terms status. Pass [refresh] to read it from the server again.
class GetCurrentAccount {
  const GetCurrentAccount(this._repository);

  final AuthRepository _repository;

  Future<Account> call({bool refresh = false}) =>
      _repository.currentAccount(refresh: refresh);
}
