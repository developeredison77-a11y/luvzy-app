import '../entities/member_profile.dart';
import '../repositories/discovery_repository.dart';

/// A member's profile with the viewer's own like and interest.
class GetMemberDetail {
  const GetMemberDetail(this._repository);

  final DiscoveryRepository _repository;

  Future<MemberDetail> call(int id) => _repository.memberDetail(id);
}
