import 'package:get_it/get_it.dart';

import 'core/api/api_support.dart';
import 'core/api/dio_api_client.dart';
import 'core/api/media_auth.dart';
import 'core/composition/app_module.dart';
import 'core/composition/session_hooks.dart';
import 'core/config/app_env.dart';
import 'core/navigation/app_navigator.dart';
import 'core/realtime/realtime_hub.dart';
import 'core/realtime/reverb_client.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/storage/token_store.dart';
import 'modules/modules.dart';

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
      ),
      dispose: (hub) => hub.dispose(),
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
          for (final module in modules) module.onSessionStarted,
        ],
        onEnded: [
          () => sl<RealtimeHub>().stop(),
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
