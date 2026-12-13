import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'data/datasources/app_permission_source.dart';
import 'data/datasources/notification_permission_source.dart';
import 'data/datasources/notification_prompt_store.dart';
import 'data/repositories/app_permissions_repository_impl.dart';
import 'data/repositories/notification_permission_repository_impl.dart';
import 'domain/repositories/app_permissions_repository.dart';
import 'domain/repositories/notification_permission_repository.dart';
import 'domain/usecases/claim_permissions_prompt_session.dart';
import 'domain/usecases/get_missing_permissions.dart';
import 'domain/usecases/get_notification_permission_status.dart';
import 'domain/usecases/open_app_permission_settings.dart';
import 'domain/usecases/open_notification_settings.dart';
import 'domain/usecases/request_app_permission.dart';
import 'domain/usecases/request_notification_permission.dart';
import 'prompt/presentation/bloc/permissions_prompt_bloc.dart';
import 'prompt/presentation/bloc/permissions_prompt_event.dart';
import 'prompt/presentation/bloc/permissions_prompt_trigger_bloc.dart';
import 'prompt/presentation/pages/permissions_prompt_page.dart';
import 'prompt/presentation/widgets/permissions_prompt_host.dart';
import 'settings_entry/presentation/bloc/notification_settings_bloc.dart';

/// Permissions module: the one owner of asking for phone permissions. A
/// branded page lists every permission still off (notifications, camera,
/// microphone, nearby devices, Picture-in-picture and, for girls, full-screen
/// incoming calls). It opens on top of Home once after every login or
/// registration (never blocking, never again in the same sign-in); Settings
/// keeps the entry to turn notifications on later.
///
/// Exports for other modules and the app core: [GetNotificationPermissionStatus]
/// (the push registration reports it to the server) and the widget
/// `NotificationPermissionTile` (settings).
class NotificationPermissionModule extends AppModule {
  const NotificationPermissionModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton<NotificationPermissionSource>(
        PluginNotificationPermissionSource.new,
      )
      ..registerLazySingleton(() => NotificationPromptStore(sl()))
      ..registerLazySingleton<NotificationPermissionRepository>(
        () => NotificationPermissionRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetNotificationPermissionStatus(sl()))
      ..registerLazySingleton(() => RequestNotificationPermission(sl()))
      ..registerLazySingleton(() => OpenNotificationSettings(sl()))
      ..registerLazySingleton<AppPermissionSource>(
        PluginAppPermissionSource.new,
      )
      ..registerLazySingleton<AppPermissionsRepository>(
        () => AppPermissionsRepositoryImpl(sl(), sl()),
      )
      // The member role and session id come from the auth module's use
      // cases; call readiness and call settings from the calls module's.
      ..registerLazySingleton(() => GetMissingPermissions(sl(), sl(), sl()))
      ..registerLazySingleton(() => RequestAppPermission(sl()))
      ..registerLazySingleton(() => OpenAppPermissionSettings(sl(), sl()))
      ..registerLazySingleton(() => ClaimPermissionsPromptSession(sl()))
      ..registerFactory(
        () => PermissionsPromptBloc(
          getMissing: sl(),
          requestPermission: sl(),
          openSettings: sl(),
        ),
      )
      ..registerFactory(
        () => PermissionsPromptTriggerBloc(
          getSessionId: sl(),
          claimSession: sl(),
          getMissing: sl(),
        ),
      )
      ..registerFactory(
        () => NotificationSettingsBloc(
          getStatus: sl(),
          requestPermission: sl(),
          openSettings: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.permissionsPrompt,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<PermissionsPromptBloc>()..add(const PermissionsPromptStarted()),
        child: const PermissionsPromptPage(),
      ),
    ),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) =>
      PermissionsPromptHost(navigator: navigator, child: child);
}
