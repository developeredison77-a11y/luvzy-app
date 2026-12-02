import '../repositories/discovery_repository.dart';

/// Likes or unlikes an online member by profile key.
class SetActiveProfileLike {
  const SetActiveProfileLike(this._repository);

  final DiscoveryRepository _repository;

  Future<bool> call(String profileKey, {required bool active}) =>
      _repository.setActiveProfileLike(profileKey, active);
}
