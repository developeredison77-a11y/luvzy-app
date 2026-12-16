import '../entities/app_notification.dart';
import '../entities/notification_preferences.dart';

/// What the member did with a notification.
enum NotificationEngagement {
  opened,
  clicked;

  String get wireName => name;
}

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

  /// Turns promotional notifications on or off; returns the saved value.
  Future<bool> setPromotionalEnabled(bool enabled);

  /// Turns a host's offline alerts on or off; returns the saved value.
  Future<bool> setOfflineAlertsEnabled(bool enabled);

  /// `GET /notification-preferences`.
  Future<NotificationPreferences> preferences();

  /// `POST /notifications/{id}/engagement`.
  Future<void> reportEngagement(int id, NotificationEngagement event);

  /// Fires when the inbox may have changed (realtime `notifications`).
  /// [includeLocalReads]: also fires right after this device marked
  /// notifications read (the bell badge); the inbox page leaves it off so it
  /// does not reload after its own reads.
  Stream<void> watchChanges({bool includeLocalReads = false});
}
