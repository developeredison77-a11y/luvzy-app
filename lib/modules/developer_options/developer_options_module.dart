import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/lifecycle/call_block.dart';
import '../../core/navigation/app_navigator.dart';
import '../../injection_container.dart';
import 'data/datasources/developer_options_platform.dart';
import 'data/repositories/developer_options_repository_impl.dart';
import 'domain/repositories/developer_options_repository.dart';
import 'domain/usecases/close_app.dart';
import 'domain/usecases/get_developer_options_enabled.dart';
import 'domain/usecases/open_developer_options_settings.dart';
import 'domain/usecases/watch_developer_options.dart';
import 'presentation/bloc/developer_options_bloc.dart';
import 'presentation/bloc/developer_options_event.dart';
import 'presentation/widgets/developer_options_gate.dart';

/// Release builds only: while Android's Developer Options are on, a popup
/// blocks the whole app (any call in progress is ended first) until they are
/// turned off. Debug and profile builds are exempt, so adb QA keeps working.
class DeveloperOptionsModule extends AppModule {
  const DeveloperOptionsModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton<DeveloperOptionsPlatform>(
        MethodChannelDeveloperOptionsPlatform.new,
      )
      ..registerLazySingleton<DeveloperOptionsRepository>(
        () => DeveloperOptionsRepositoryImpl(sl()),
      )
      ..registerLazySingleton(() => GetDeveloperOptionsEnabled(sl()))
      ..registerLazySingleton(() => OpenDeveloperOptionsSettings(sl()))
      ..registerLazySingleton(() => WatchDeveloperOptions(sl()))
      ..registerLazySingleton(() => CloseApp(sl()))
      // App-scoped: one gate for the whole app.
      ..registerLazySingleton(
        () => DeveloperOptionsBloc(
          getEnabled: sl(),
          openSettings: sl(),
          closeApp: sl(),
          watchChanges: sl(),
          callBlock: sl<CallBlock>(),
          foreground: sl<AppLifecycle>().changes,
          resumes: sl<AppLifecycle>().resumes,
          enforced: kReleaseMode,
          callInProgress: () => sl<CallActivity>().isInProgress,
          callActivity: sl<CallActivity>().changes,
          endCalls: () => sl<CallActivity>().endAll(),
        ),
        dispose: (bloc) => bloc.close(),
      );
  }

  @override
  List<BlocProvider> rootProviders() => [
    BlocProvider<DeveloperOptionsBloc>.value(
      value: sl<DeveloperOptionsBloc>()..add(const DeveloperOptionsStarted()),
    ),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) =>
      DeveloperOptionsGate(backBlockers: navigator.backBlockers, child: child);
}
