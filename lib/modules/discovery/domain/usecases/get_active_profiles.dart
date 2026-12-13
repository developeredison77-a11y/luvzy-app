import '../entities/active_profile.dart';
import '../repositories/discovery_repository.dart';

/// Members online now (the Home strip).
class GetActiveProfiles {
  const GetActiveProfiles(this._repository);

  final DiscoveryRepository _repository;

  /// [limit] caps the list (the Home strip).
  Future<ActiveProfiles> call({required int limit}) =>
      _repository.activeProfiles(limit: limit);
}
