import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/notifications/data/datasources/notifications_remote_data_source.dart';
import 'package:luvzy_app/modules/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:luvzy_app/modules/notifications/domain/repositories/notifications_repository.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_notifications_page.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/mark_all_notifications_read.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/mark_notification_read.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/report_notification_engagement.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/watch_notification_changes.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';

import '../support/module_test_kit.dart';

/// The notifications module wired over [kit]'s fake API and realtime hub.
class NotificationsKit {
  NotificationsKit(this.kit)
    : repository = NotificationsRepositoryImpl(
        NotificationsRemoteDataSource(kit.api),
        kit.hub,
      );

  final ModuleTestKit kit;
  final NotificationsRepository repository;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  InboxBloc inboxBloc() => InboxBloc(
    getPage: GetNotificationsPage(repository),
    markRead: MarkNotificationRead(repository),
    markAllRead: MarkAllNotificationsRead(repository),
    reportEngagement: ReportNotificationEngagement(repository),
    watchChanges: WatchNotificationChanges(repository),
  );
}
