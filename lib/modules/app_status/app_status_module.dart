import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/dio_api_client.dart';
import '../../core/app_info/app_info.dart';
import '../../core/composition/app_module.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/domain/usecases/sign_out.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/app_status_remote_data_source.dart';
import 'data/repositories/app_status_repository_impl.dart';
import 'domain/repositories/app_status_repository.dart';
import 'domain/usecases/get_app_status.dart';
import 'domain/usecases/get_installed_version.dart';
import 'domain/usecases/open_store.dart';
import 'domain/usecases/watch_app_status.dart';
import 'force_update/presentation/pages/force_update_page.dart';
import 'gate/app_status_redirect.dart';
import 'gate/presentation/bloc/app_status_bloc.dart';
import 'gate/presentation/bloc/app_status_event.dart';
import 'gate/presentation/widgets/app_status_listener.dart';
import 'gate/presentation/widgets/session_recovery_listener.dart';
import 'maintenance/presentation/pages/maintenance_page.dart';
import 'migration/presentation/pages/migration_page.dart';

/// The version gate, the maintenance page and the migration page: the
/// server's app status decides whether the app may be used. Its redirect
/// runs first, so a block wins over every other page (never over a call in
/// progress, see [AppStatusBloc]).
class AppStatusModule extends AppModule {
  const AppStatusModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => AppStatusRemoteDataSource(sl()))
      ..registerLazySingleton<AppStatusRepository>(
        () => AppStatusRepositoryImpl(
          remote: sl(),
          realtime: sl(),
          hints: sl<DioApiClient>().appStatusHints,
          appInfo: sl<AppInfo>(),
        ),
      )
      ..registerLazySingleton(() => GetAppStatus(sl()))
      ..registerLazySingleton(() => WatchAppStatusRealtime(sl()))
      ..registerLazySingleton(() => WatchAppStatusHints(sl()))
      ..registerLazySingleton(() => GetInstalledVersion(sl()))
      ..registerLazySingleton(() => OpenStore(sl()))
      // App-scoped: one gate for the whole app.
      ..registerLazySingleton(
        () => AppStatusBloc(
          getAppStatus: sl(),
          getInstalledVersion: sl(),
          openStore: sl(),
          signOut: sl<SignOut>(),
          watchRealtime: sl(),
          watchHints: sl(),
          lifecycle: sl<AppLifecycle>(),
          callInProgress: () => sl<CallActivity>().isInProgress,
          callActivity: sl<CallActivity>().changes,
        ),
        dispose: (bloc) => bloc.close(),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.maintenance,
      builder: (context, state) => BlocBuilder<AuthGateBloc, AuthGateState>(
        builder: (context, gate) => MaintenancePage(
          signedIn: gate is! AuthGateSignedOut && gate is! AuthGateChecking,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.appMigration,
      builder: (context, state) => BlocBuilder<AuthGateBloc, AuthGateState>(
        builder: (context, gate) => MigrationPage(
          signedIn: gate is! AuthGateSignedOut && gate is! AuthGateChecking,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.appUpdate,
      builder: (context, state) => BlocBuilder<AuthGateBloc, AuthGateState>(
        builder: (context, gate) => ForceUpdatePage(
          signedIn: gate is! AuthGateSignedOut && gate is! AuthGateChecking,
        ),
      ),
    ),
  ];

  @override
  List<BlocProvider> rootProviders() => [
    BlocProvider<AppStatusBloc>.value(
      value: sl<AppStatusBloc>()..add(const AppStatusStarted()),
    ),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) =>
      SessionRecoveryListener(
        child: AppStatusListener(navigator: navigator, child: child),
      );

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      appStatusRedirect(sl<AppStatusBloc>().state, state.uri.path);
}
