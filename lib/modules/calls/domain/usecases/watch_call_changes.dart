import '../repositories/call_repository.dart';

/// Fires when the server says calls changed, or after a socket reconnect.
class WatchCallChanges {
  const WatchCallChanges(this._repository);

  final CallRepository _repository;

  Stream<void> call() => _repository.watchChanges();

  /// Whether the live connection is up now.
  bool get isLive => _repository.isLive;
}
