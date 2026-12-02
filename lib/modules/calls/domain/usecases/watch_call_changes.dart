import '../repositories/call_repository.dart';

/// Fires when the server says calls changed, or after a socket reconnect.
class WatchCallChanges {
  const WatchCallChanges(this._repository);

  final CallRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
