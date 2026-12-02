import '../repositories/profile_repository.dart';

/// Presence the server applied after each successful [SetPresence] call in
/// this app. Screens showing presence (shell header, home, settings, my
/// profile) listen to stay in step without waiting for a socket event.
class WatchPresence {
  const WatchPresence(this._repository);

  final ProfileRepository _repository;

  Stream<bool> call() => _repository.watchPresence();
}
