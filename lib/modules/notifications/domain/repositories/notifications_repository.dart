import '../entities/app_notification.dart';

/// The member's in-app notifications. Throws `Failure`.
abstract interface class NotificationsRepository {
  Future<NotificationPage> page({
    required NotificationCategory category,
    required int page,
  });

  Future<void> markRead(int id);

  Future<void> markAllRead();

  /// Unread notifications in the whole inbox.
  Future<int> unreadCount();

  /// Turns notifications on or off; returns the saved value.
  Future<bool> setEnabled(bool enabled);

  /// Fires when the inbox may have changed (realtime `notifications`).
  Stream<void> watchChanges();
}
