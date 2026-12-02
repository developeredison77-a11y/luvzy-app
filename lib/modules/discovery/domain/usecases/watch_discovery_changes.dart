import '../repositories/discovery_repository.dart';

/// Fires when a member list may have changed.
class WatchDiscoveryChanges {
  const WatchDiscoveryChanges(this._repository);

  final DiscoveryRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
