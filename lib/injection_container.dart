import 'package:get_it/get_it.dart';

import 'core/api/api_support.dart';
import 'core/api/dio_api_client.dart';
import 'core/app_info/app_info.dart';
import 'core/api/media_auth.dart';
import 'core/composition/app_module.dart';
import 'core/composition/session_hooks.dart';
import 'core/config/app_env.dart';
import 'core/lifecycle/app_lifecycle.dart';
import 'core/lifecycle/call_activity.dart';
import 'core/lifecycle/call_block.dart';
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
import 'modules/calls/domain/services/call_device_services.dart';
import 'modules/calls/domain/usecases/get_call_alerts_readiness.dart';
import 'modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'modules/calls/incoming/presentation/bloc/incoming_call_state.dart';
import 'modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'modules/calls/live_call/presentation/bloc/active_call_event.dart';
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
  // Read once: every API request sends it as `X-App-Version`.
  final AppInfo appInfo = MethodChannelAppInfo();
  final appVersion = await appInfo.installedVersion();

  sl
    ..registerSingleton<AppEnv>(environment)
    ..registerSingleton<AppInfo>(appInfo)
    ..registerLazySingleton<SecureStorageService>(SecureStorageService.new)
    ..registerLazySingleton<TokenStore>(() => SecureTokenStore(sl()))
    ..registerLazySingleton<DioApiClient>(
      () => DioApiClient(tokenStore: sl(), env: sl(), appVersion: appVersion),
      dispose: (client) => client.dispose(),
    )
    ..registerLazySingleton<MediaAuth>(() => MediaAuth(sl()))
    ..registerLazySingleton<ReverbClient>(
      () => ReverbClient(api: sl(), env: sl()),
      dispose: (client) => client.dispose(),
    )
    // The one app lifecycle observer (`main` starts it): the socket, polls
    // and page reloads pause in the background through it.
    ..registerLazySingleton<AppLifecycle>(
      AppLifecycle.new,
      dispose: (lifecycle) => lifecycle.dispose(),
    )
    // Whether a call is ringing, active or ending, and when that changes:
    // the app status gate never interrupts one.
    ..registerLazySingleton<CallActivity>(
      () => CallActivity(
        inProgress: () =>
            sl<ActiveCallBloc>().state.isActive ||
            sl<IncomingCallBloc>().state is! IncomingCallIdle,
        triggers: [sl<ActiveCallBloc>().stream, sl<IncomingCallBloc>().stream],
        // Hang up through the calls module: the server is told, a ringing
        // call is declined, a placed one is cancelled.
        end: () {
          final active = sl<ActiveCallBloc>();
          if (active.state.isActive) {
            active.add(const ActiveCallHangUpRequested());
          }
          final incoming = sl<IncomingCallBloc>();
          // Ringing, or answered from the notification and not yet accepted.
          if (incoming.state is IncomingCallRinging ||
              incoming.state is IncomingCallAnswering) {
            incoming.add(const IncomingCallDeclined());
          }
        },
      ),
    )
    // Whether calls are forbidden (the developer options gate is up).
    ..registerLazySingleton<CallBlock>(CallBlock.new)
    ..registerLazySingleton<RealtimeHub>(
      () => RealtimeHub(
        client: sl(),
        sessionSignals: sl<DioApiClient>().sessionSignals,
        onSessionEnded: sl<DioApiClient>().expireSession,
        lifecycle: sl<AppLifecycle>(),
        // The socket closes in the background, but never under a call that
        // is ringing, being placed, running or ending.
        callInProgress: () =>
            sl<ActiveCallBloc>().state.isActive ||
            sl<IncomingCallBloc>().state is! IncomingCallIdle,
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
        // The call setup probe: whether the incoming-call channel is on and
        // the lock-screen takeover is allowed.
        callAlertsState: () async {
          final readiness = await sl<GetCallAlertsReadiness>()();
          return (
            channel: readiness.callChannel ? 'enabled' : 'blocked',
            fullScreen: readiness.fullScreen ? 'granted' : 'denied',
          );
        },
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
        // Navigation must never end a call: while one is active a tap pushes
        // on top of it instead of replacing the stack.
        isCallActive: () => sl<ActiveCallBloc>().state.isActive,
        // The call may show over the lock screen: a tap that opens the rest of
        // the app unlocks the phone first.
        requestUnlock: () async {
          final keyguard = sl<CallKeyguard>();
          return !await keyguard.isLocked() || await keyguard.requestDismiss();
        },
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
