import '../entities/interaction.dart';
import '../repositories/discovery_repository.dart';

/// Likes, shows interest in, follows or blocks a member, or takes it back.
/// Returns the state the server applied.
class SetInteraction {
  const SetInteraction(this._repository);

  final DiscoveryRepository _repository;

  Future<bool> call(int id, InteractionType type, {required bool active}) =>
      _repository.setInteraction(id, type, active);
}
