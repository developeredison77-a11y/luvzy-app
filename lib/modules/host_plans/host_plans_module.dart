import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'data/datasources/host_plans_remote_data_source.dart';
import 'data/repositories/host_plans_repository_impl.dart';
import 'domain/repositories/host_plans_repository.dart';
import 'domain/usecases/get_current_host_plan.dart';
import 'domain/usecases/get_host_plans.dart';
import 'domain/usecases/select_host_plan.dart';
import 'domain/usecases/watch_host_plan_changes.dart';
import 'plans/presentation/bloc/host_plans_bloc.dart';
import 'plans/presentation/bloc/host_plans_event.dart';
import 'plans/presentation/pages/host_plans_page.dart';

/// Host plans module (hosts only): the server's plans with their coin
/// prices and the host's earnings, her current plan, and the switch
/// (`PUT /host/plans/selection`). A plan change request that the wait does
/// not allow opens the contact form prefilled (`topic=host_plan`).
class HostPlansModule extends AppModule {
  const HostPlansModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => HostPlansRemoteDataSource(sl()))
      ..registerLazySingleton<HostPlansRepository>(
        () => HostPlansRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetHostPlans(sl()))
      ..registerLazySingleton(() => GetCurrentHostPlan(sl()))
      ..registerLazySingleton(() => SelectHostPlan(sl()))
      ..registerLazySingleton(() => WatchHostPlanChanges(sl()))
      ..registerFactory(
        () => HostPlansBloc(
          getPlans: sl(),
          getCurrent: sl(),
          selectPlan: sl(),
          watchChanges: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.hostPlans,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<HostPlansBloc>()..add(const HostPlansStarted()),
        child: const HostPlansPage(),
      ),
    ),
  ];
}
