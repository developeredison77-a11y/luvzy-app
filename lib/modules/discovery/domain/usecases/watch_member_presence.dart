import '../entities/member_presence.dart';
import '../repositories/discovery_repository.dart';

/// Presence changes of listed members, as they happen (last value per member
/// wins within a batch).
class WatchMemberPresence {
  const WatchMemberPresence(this._repository);

  final DiscoveryRepository _repository;

  Stream<List<MemberPresence>> call() => _repository.watchPresence();
}
