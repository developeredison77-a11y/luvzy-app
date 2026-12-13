import '../repositories/notification_permission_repository.dart';

/// Opens the phone settings page for LUVZY.
class OpenNotificationSettings {
  const OpenNotificationSettings(this._repository);

  final NotificationPermissionRepository _repository;

  Future<void> call() => _repository.openSettings();
}
