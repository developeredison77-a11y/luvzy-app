import '../repositories/support_repository.dart';

/// Live support updates: [call] fires when requests may have changed;
/// [isLive] says whether the live connection is up (poll otherwise).
class WatchSupportChanges {
  const WatchSupportChanges(this._repository);

  final SupportRepository _repository;

  Stream<void> call() => _repository.watchChanges();

  bool get isLive => _repository.isLive;
}
