import '../entities/active_profile.dart';
import '../repositories/discovery_repository.dart';

/// Members online now (the Home strip and the girls' Calls section).
class GetActiveProfiles {
  const GetActiveProfiles(this._repository);

  final DiscoveryRepository _repository;

  Future<ActiveProfiles> call() => _repository.activeProfiles();
}
