import '../repositories/profile_repository.dart';

/// Fires when the member's profile or presence may have changed.
class WatchProfileChanges {
  const WatchProfileChanges(this._repository);

  final ProfileRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
