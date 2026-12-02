import '../repositories/notifications_repository.dart';

/// Unread notifications in the whole inbox (header badge).
class GetUnreadNotificationCount {
  const GetUnreadNotificationCount(this._repository);

  final NotificationsRepository _repository;

  Future<int> call() => _repository.unreadCount();
}
