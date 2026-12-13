import '../entities/notification_permission_status.dart';

/// The notification permission and the "already asked" memory. Never
/// throws: a failing platform reads as [NotificationPermissionStatus.denied].
abstract interface class NotificationPermissionRepository {
  Future<NotificationPermissionStatus> status();

  /// Shows the system prompt (when the system still allows it) and returns
  /// the resulting status.
  Future<NotificationPermissionStatus> request();

  /// Opens the phone's settings page for LUVZY.
  Future<void> openSettings();
}
