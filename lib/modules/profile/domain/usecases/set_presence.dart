import '../repositories/profile_repository.dart';

/// Sets the member's presence (`PATCH /home/presence`): girls choose,
/// boys are always online server-side. Returns the presence the server
/// applied.
class SetPresence {
  const SetPresence(this._repository);

  final ProfileRepository _repository;

  Future<bool> call(bool online) => _repository.setPresence(online);
}
