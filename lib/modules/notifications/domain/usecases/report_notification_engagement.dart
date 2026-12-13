import '../repositories/notifications_repository.dart';

/// Tells the server what the member did with a notification: `opened`
/// (tapped it in the system tray) or `clicked` (tapped it in the inbox).
/// Best effort: the server sets each timestamp once.
class ReportNotificationEngagement {
  const ReportNotificationEngagement(this._repository);

  final NotificationsRepository _repository;

  Future<void> call(int id, NotificationEngagement event) =>
      _repository.reportEngagement(id, event);
}
