import '../repositories/profile_repository.dart';

/// Fires when the server set the host offline because she declined or missed
/// several calls in a row. The header shows a toast and the switch follows
/// the profile reload that comes with it.
class WatchAutoOffline {
  const WatchAutoOffline(this._repository);

  final ProfileRepository _repository;

  Stream<void> call() => _repository.watchAutoOffline();
}
