import '../entities/blocked_member.dart';
import '../repositories/safety_repository.dart';

/// One page of the members the signed-in member blocked.
class GetBlockedMembers {
  const GetBlockedMembers(this._repository);

  final SafetyRepository _repository;

  Future<BlockedMembersPage> call({int page = 1, int perPage = 20}) =>
      _repository.blockedMembers(page: page, perPage: perPage);
}
