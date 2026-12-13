import '../repositories/ratings_repository.dart';

/// Fires when new ratings may have arrived.
class WatchRatingsChanges {
  const WatchRatingsChanges(this._repository);

  final RatingsRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
