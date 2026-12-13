import '../entities/notification_permission_status.dart';
import '../repositories/notification_permission_repository.dart';

/// The current notification permission.
class GetNotificationPermissionStatus {
  const GetNotificationPermissionStatus(this._repository);

  final NotificationPermissionRepository _repository;

  Future<NotificationPermissionStatus> call() => _repository.status();
}
