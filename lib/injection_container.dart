import 'package:get_it/get_it.dart';

import 'core/api/api_support.dart';
import 'core/api/dio_api_client.dart';
import 'core/api/media_auth.dart';
import 'core/composition/app_module.dart';
import 'core/composition/session_hooks.dart';
import 'core/config/app_env.dart';
import 'core/navigation/app_navigator.dart';
import 'core/phone/phone_auth_service.dart';
import 'core/push/notification_tap_source.dart';
import 'core/push/notification_taps.dart';
import 'core/push/push_device_remote_data_source.dart';
import 'core/push/push_messaging.dart';
import 'core/push/push_registrar.dart';
import 'core/realtime/realtime_hub.dart';
import 'core/realtime/reverb_client.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/storage/token_store.dart';
import 'modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'modules/modules.dart';
import 'modules/notification_permission/domain/usecases/get_notification_permission_status.dart';
import 'modules/notifications/domain/repositories/notifications_repository.dart';
import 'modules/notifications/domain/usecases/report_notification_engagement.dart';
import 'shared/widgets/app_toast.dart';

/// The app's one service locator.
final GetIt sl = GetIt.instance;

/// Registers core services, then every module's dependencies (in
/// [modules] order). Call once before `runApp`.
Future<void> initDependencyInjection({
  List<AppModule> modules = appModules,
  AppEnv? env,
}) async {
  final environment = env ?? AppEnv.fromDotenv();
  ApiSupport.configure(environment);

  sl
    ..registerSingleton<AppEnv>(environment)
    ..registerLazySingleton<SecureStorageService>(SecureStorageService.new)
    ..registerLazySingleton<TokenStore>(() => SecureTokenStore(sl()))
    ..registerLazySingleton<DioApiClient>(
      () => DioApiClient(tokenStore: sl(), env: sl()),
      dispose: (client) => client.dispose(),
    )
    ..registerLazySingleton<MediaAuth>(() => MediaAuth(sl()))
    ..registerLazySingleton<ReverbClient>(
      () => ReverbClient(api: sl(), env: sl()),
      dispose: (client) => client.dispose(),
    )
    ..registerLazySingleton<RealtimeHub>(
      () => RealtimeHub(
        client: sl(),
        sessionSignals: sl<DioApiClient>().sessionSignals,
        onSessionEnded: sl<DioApiClient>().expireSession,
      ),
      dispose: (hub) => hub.dispose(),
    )
    ..registerLazySingleton<PushMessaging>(MethodChannelPushMessaging.new)
    ..registerLazySingleton<PushRegistrar>(
      () => PushRegistrar(
        messaging: sl(),
        devices: PushDeviceRemoteDataSource(sl()),
        // The notification module owns the permission; the server only
        // stores its wire value (granted, denied or unknown).
        notificationsPermission: () async =>
            (await sl<GetNotificationPermissionStatus>()()).wireValue,
      ),
    )
    ..registerLazySingleton<PhoneAuthService>(MethodChannelPhoneAuthService.new)
    ..registerLazySingleton<NotificationTapSource>(
      MethodChannelNotificationTapSource.new,
    )
    ..registerLazySingleton<NotificationTaps>(
      () => NotificationTaps(
        source: sl(),
        go: (path) => sl<AppNavigator>().go(path),
        push: (path) => sl<AppNavigator>().push(path),
        isSignedIn: () => sl<AuthGateBloc>().state is AuthGateActive,
        reportOpened: (id) => sl<ReportNotificationEngagement>()(
          id,
          NotificationEngagement.opened,
        ),
        presentForeground: (event) {
          final context = sl<AppNavigator>().navigatorKey.currentContext;
          if (context == null) return;
          final text = [
            event.title,
            event.body,
          ].where((part) => part.trim().isNotEmpty).join(': ');
          AppToast.show(
            context,
            text,
            onTap: () => sl<NotificationTaps>().open(event),
          );
        },
      ),
      dispose: (taps) => taps.dispose(),
    )
    // The auth module calls these when a session starts, changes gate or
    // ends.
    ..registerLazySingleton<SessionHooks>(
      () => SessionHooks(
        onStarted: [
          (session) => sl<RealtimeHub>().start(
            userId: session.userId,
            role: session.role,
            membersChannel: session.isActive,
          ),
          (session) => sl<PushRegistrar>().startInBackground(session),
          (session) => sl<NotificationTaps>().onSessionStarted(session),
          for (final module in modules) module.onSessionStarted,
        ],
        onEnded: [
          () => sl<RealtimeHub>().stop(),
          () => sl<PushRegistrar>().stopInBackground(),
          () => sl<NotificationTaps>().onSessionEnded(),
          for (final module in modules) module.onSessionEnded,
        ],
      ),
    )
    ..registerLazySingleton<AppNavigator>(
      () => AppNavigator(modules: modules),
      dispose: (navigator) => navigator.dispose(),
    );

  for (final module in modules) {
    module.register(sl);
  }
}
