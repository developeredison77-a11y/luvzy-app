import '../repositories/discovery_repository.dart';

/// Sends or withdraws interest in an online member by profile key.
class SetActiveProfileInterest {
  const SetActiveProfileInterest(this._repository);

  final DiscoveryRepository _repository;

  Future<bool> call(String profileKey, {required bool active}) =>
      _repository.setActiveProfileInterest(profileKey, active);
}
