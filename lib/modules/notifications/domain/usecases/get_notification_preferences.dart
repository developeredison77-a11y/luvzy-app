import '../entities/notification_preferences.dart';
import '../repositories/notifications_repository.dart';

/// Reads both notification switches (`GET /notification-preferences`).
class GetNotificationPreferences {
  const GetNotificationPreferences(this._repository);

  final NotificationsRepository _repository;

  Future<NotificationPreferences> call() => _repository.preferences();
}
