import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_data_source.dart';
import '../models/notification_models.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  const NotificationsRepositoryImpl(this._remote, this._realtime);

  final NotificationsRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<NotificationPage> page({
    required NotificationCategory category,
    required int page,
  }) => guardApi(() async {
    final json = await _remote.page(
      category: category == NotificationCategory.all ? null : category.wireName,
      page: page,
    );
    return NotificationPageModel.fromJson(json, requestedPage: page);
  });

  @override
  Future<void> markRead(int id) => guardApi(() => _remote.markRead(id));

  @override
  Future<void> markAllRead() => guardApi(_remote.markAllRead);

  @override
  Future<int> unreadCount() => guardApi(() async {
    final json = await _remote.page(page: 1);
    return asInt(asMap(json['meta'])['unread_count']);
  });

  @override
  Future<bool> setEnabled(bool enabled) => guardApi(() async {
    final json = await _remote.setEnabled(enabled);
    final saved = json['notifications_enabled'];
    return saved == null ? enabled : asBool(saved);
  });

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.notifications});
}
