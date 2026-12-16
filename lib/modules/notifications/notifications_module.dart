import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'data/datasources/notifications_remote_data_source.dart';
import 'data/repositories/notifications_repository_impl.dart';
import 'domain/repositories/notifications_repository.dart';
import 'domain/usecases/get_notifications_page.dart';
import 'domain/usecases/get_notification_preferences.dart';
import 'domain/usecases/get_unread_notification_count.dart';
import 'domain/usecases/mark_all_notifications_read.dart';
import 'domain/usecases/mark_notification_read.dart';
import 'domain/usecases/report_notification_engagement.dart';
import 'domain/usecases/set_notifications_enabled.dart';
import 'domain/usecases/set_offline_alerts_enabled.dart';
import 'domain/usecases/set_promotional_notifications_enabled.dart';
import 'domain/usecases/watch_notification_changes.dart';
import 'inbox/presentation/bloc/inbox_bloc.dart';
import 'inbox/presentation/bloc/inbox_event.dart';
import 'inbox/presentation/pages/inbox_page.dart';

/// Notifications module: the inbox page.
///
/// Exports for other modules: [SetNotificationsEnabled] (settings),
/// [GetUnreadNotificationCount] and [WatchNotificationChanges] (shell
/// badge).
class NotificationsModule extends AppModule {
  const NotificationsModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => NotificationsRemoteDataSource(sl()))
      ..registerLazySingleton<NotificationsRepository>(
        () => NotificationsRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetNotificationsPage(sl()))
      ..registerLazySingleton(() => MarkNotificationRead(sl()))
      ..registerLazySingleton(() => MarkAllNotificationsRead(sl()))
      ..registerLazySingleton(() => GetUnreadNotificationCount(sl()))
      ..registerLazySingleton(() => SetNotificationsEnabled(sl()))
      ..registerLazySingleton(() => SetPromotionalNotificationsEnabled(sl()))
      ..registerLazySingleton(() => SetOfflineAlertsEnabled(sl()))
      ..registerLazySingleton(() => GetNotificationPreferences(sl()))
      ..registerLazySingleton(() => ReportNotificationEngagement(sl()))
      ..registerLazySingleton(() => WatchNotificationChanges(sl()))
      ..registerFactory(
        () => InboxBloc(
          getPage: sl(),
          markRead: sl(),
          markAllRead: sl(),
          reportEngagement: sl(),
          watchChanges: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.notifications,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<InboxBloc>()..add(const InboxStarted()),
        child: const InboxPage(),
      ),
    ),
  ];
}
