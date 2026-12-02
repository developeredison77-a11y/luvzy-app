import '../entities/blocked_member.dart';
import '../repositories/safety_repository.dart';

/// Blocks a member on LUVZY ([BlockScope.all]) or for messages only.
class BlockMember {
  const BlockMember(this._repository);

  final SafetyRepository _repository;

  Future<void> call(int userId, {BlockScope scope = BlockScope.all}) =>
      _repository.block(userId, scope);
}
