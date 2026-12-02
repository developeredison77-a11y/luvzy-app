import '../repositories/stories_repository.dart';

/// Fires when the server says stories changed, or after a socket reconnect.
/// Reload what you show.
class WatchStoryChanges {
  const WatchStoryChanges(this._repository);

  final StoriesRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
