import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/entities/notification_preferences.dart';
import '../../domain/repositories/notifications_repository.dart';
import '../datasources/notifications_remote_data_source.dart';
import '../models/notification_models.dart';

class NotificationsRepositoryImpl implements NotificationsRepository {
  NotificationsRepositoryImpl(this._remote, this._realtime);

  final NotificationsRemoteDataSource _remote;
  final RealtimeHub _realtime;

  /// This device's own reads: the bell badge resets at once, without waiting
  /// for the server's realtime `notifications` update (which may be late or
  /// missing when realtime is down).
  final StreamController<void> _localReads = StreamController<void>.broadcast();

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
  Future<void> markRead(int id) => guardApi(() async {
    await _remote.markRead(id);
    _localReads.add(null);
  });

  @override
  Future<void> markAllRead() => guardApi(() async {
    await _remote.markAllRead();
    _localReads.add(null);
  });

  @override
  Future<int> unreadCount() => guardApi(() async {
    final json = await _remote.page(page: 1);
    return asInt(asMap(json['meta'])['unread_count']);
  });

  @override
  Future<void> reportEngagement(int id, NotificationEngagement event) =>
      guardApi(() async {
        await _remote.reportEngagement(
          id,
          event: event.wireName,
          source: event == NotificationEngagement.opened ? 'push' : 'inbox',
        );
      });

  @override
  Future<bool> setEnabled(bool enabled) => guardApi(() async {
    final json = await _remote.setEnabled(enabled);
    final saved = json['notifications_enabled'];
    return saved == null ? enabled : asBool(saved);
  });

  @override
  Future<bool> setOfflineAlertsEnabled(bool enabled) => guardApi(() async {
    final json = await _remote.setOfflineAlertsEnabled(enabled);
    final saved = json['offline_alerts_enabled'];
    return saved == null ? enabled : asBool(saved);
  });

  @override
  Future<bool> setPromotionalEnabled(bool enabled) => guardApi(() async {
    final json = await _remote.setPromotionalEnabled(enabled);
    final saved = json['promotional_notifications_enabled'];
    return saved == null ? enabled : asBool(saved);
  });

  @override
  Future<NotificationPreferences> preferences() => guardApi(() async {
    final json = await _remote.preferences();
    return NotificationPreferences(
      notificationsEnabled: _flag(json['notifications_enabled']),
      promotionalEnabled: _flag(json['promotional_notifications_enabled']),
      // Absent for boys: the switch is not offered.
      offlineAlertsEnabled: json['offline_alerts_enabled'] == null
          ? null
          : asBool(json['offline_alerts_enabled']),
    );
  });

  /// A missing switch is on, as on the server for a member with no profile.
  static bool _flag(Object? value) => value == null ? true : asBool(value);

  @override
  Stream<void> watchChanges({bool includeLocalReads = false}) {
    if (!includeLocalReads) {
      return _realtime.changesOf(const {RealtimeResource.notifications});
    }
    StreamSubscription<void>? remote;
    StreamSubscription<void>? local;
    late final StreamController<void> merged;
    merged = StreamController<void>(
      onListen: () {
        remote = _realtime
            .changesOf(const {RealtimeResource.notifications})
            .listen(merged.add, onError: merged.addError);
        local = _localReads.stream.listen(merged.add);
      },
      onCancel: () async {
        await remote?.cancel();
        await local?.cancel();
      },
    );
    return merged.stream;
  }
}
