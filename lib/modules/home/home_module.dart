import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../stories/rail/presentation/bloc/stories_rail_bloc.dart';
import '../stories/rail/presentation/bloc/stories_rail_event.dart';
import 'home/presentation/bloc/home_bloc.dart';
import 'home/presentation/bloc/home_event.dart';
import 'home/presentation/pages/home_page.dart';

/// Home module: the first page of the signed-in shell (`AppRoutes.home`).
///
/// It reads other modules' use cases only: the member's profile and
/// presence (profile), the members online now and interest (discovery), the
/// coin balance (wallet) and call activity (calls); the stories strip is
/// the stories module's `StoriesRail`.
class HomeModule extends AppModule {
  const HomeModule();

  @override
  void register(GetIt sl) {
    sl.registerFactory(
      () => HomeBloc(
        getMyProfile: sl(),
        watchProfileChanges: sl(),
        setPresence: sl(),
        watchPresence: sl(),
        getActiveProfiles: sl(),
        setInterest: sl(),
        watchDiscoveryChanges: sl(),
        getWalletSummary: sl(),
        watchWalletChanges: sl(),
        watchCallActivity: sl(),
      ),
    );
  }

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => sl<HomeBloc>()..add(const HomeStarted())),
          BlocProvider(
            create: (_) =>
                sl<StoriesRailBloc>()..add(const StoriesRailStarted()),
          ),
        ],
        child: const HomePage(),
      ),
    ),
  ];
}
