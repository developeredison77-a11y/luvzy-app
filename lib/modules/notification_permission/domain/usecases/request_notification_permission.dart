import '../entities/notification_permission_status.dart';
import '../repositories/notification_permission_repository.dart';

/// Shows the system prompt; returns the resulting status.
class RequestNotificationPermission {
  const RequestNotificationPermission(this._repository);

  final NotificationPermissionRepository _repository;

  Future<NotificationPermissionStatus> call() => _repository.request();
}
