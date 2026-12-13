import '../repositories/notifications_repository.dart';

/// Fires when the inbox may have changed.
class WatchNotificationChanges {
  const WatchNotificationChanges(this._repository);

  final NotificationsRepository _repository;

  Stream<void> call({bool includeLocalReads = false}) =>
      _repository.watchChanges(includeLocalReads: includeLocalReads);
}
