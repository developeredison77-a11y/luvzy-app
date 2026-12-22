import '../repositories/discovery_repository.dart';

/// Fires when a member list may have changed.
class WatchDiscoveryChanges {
  const WatchDiscoveryChanges(this._repository);

  final DiscoveryRepository _repository;

  /// With [excludePresenceOnly], batches that only report a presence change
  /// are left out.
  Stream<void> call({bool excludePresenceOnly = false}) =>
      _repository.watchChanges(excludePresenceOnly: excludePresenceOnly);

  /// Fires only for batches that report nothing but a presence change.
  Stream<void> presenceOnly() => _repository.watchPresenceOnlyChanges();
}
