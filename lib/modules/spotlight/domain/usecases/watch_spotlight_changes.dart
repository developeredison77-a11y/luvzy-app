import '../repositories/spotlight_repository.dart';

/// Live Spotlight updates (bookings, calendar, balance, profile).
class WatchSpotlightChanges {
  const WatchSpotlightChanges(this._repository);

  final SpotlightRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
