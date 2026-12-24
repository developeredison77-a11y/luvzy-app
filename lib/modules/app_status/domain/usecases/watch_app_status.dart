import '../repositories/app_status_repository.dart';

/// Realtime hints that the app status changed.
class WatchAppStatusRealtime {
  const WatchAppStatusRealtime(this._repository);

  final AppStatusRepository _repository;

  Stream<void> call() => _repository.watchRealtimeChanges();
}

/// API answers (426, 503 maintenance) that hint the app status changed.
class WatchAppStatusHints {
  const WatchAppStatusHints(this._repository);

  final AppStatusRepository _repository;

  Stream<void> call() => _repository.watchHints();
}
