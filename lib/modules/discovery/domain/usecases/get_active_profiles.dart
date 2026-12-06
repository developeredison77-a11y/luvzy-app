import '../entities/active_profile.dart';
import '../repositories/discovery_repository.dart';

/// Members online now (the Home strip and the girls' Calls section).
class GetActiveProfiles {
  const GetActiveProfiles(this._repository);

  final DiscoveryRepository _repository;

  /// [limit] caps the list (the Home strip); null returns every profile.
  Future<ActiveProfiles> call({int? limit}) =>
      _repository.activeProfiles(limit: limit);
}
