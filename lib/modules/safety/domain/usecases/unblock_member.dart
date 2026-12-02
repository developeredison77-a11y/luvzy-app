import '../entities/blocked_member.dart';
import '../repositories/safety_repository.dart';

/// Removes a block in the scope it was made with.
class UnblockMember {
  const UnblockMember(this._repository);

  final SafetyRepository _repository;

  Future<void> call(int userId, {BlockScope scope = BlockScope.all}) =>
      _repository.unblock(userId, scope);
}
