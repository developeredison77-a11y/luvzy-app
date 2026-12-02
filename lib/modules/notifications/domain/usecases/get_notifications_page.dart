import '../entities/app_notification.dart';
import '../repositories/notifications_repository.dart';

class GetNotificationsPage {
  const GetNotificationsPage(this._repository);

  final NotificationsRepository _repository;

  Future<NotificationPage> call({
    NotificationCategory category = NotificationCategory.all,
    int page = 1,
  }) => _repository.page(category: category, page: page);
}
