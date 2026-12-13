import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../stories/rail/presentation/bloc/stories_rail_bloc.dart';
import '../stories/rail/presentation/bloc/stories_rail_event.dart';
import 'domain/usecases/get_home_likes.dart';
import 'domain/usecases/get_home_spotlight.dart';
import 'home/presentation/bloc/home_bloc.dart';
import 'home/presentation/bloc/home_event.dart';
import 'home/presentation/pages/home_page.dart';
import 'home/presentation/widgets/home_skeleton_hint.dart';

/// Home module: the first page of the signed-in shell (`AppRoutes.home`).
///
/// It reads other modules' use cases only: the member's profile (profile),
/// the members online now, likes and interest (discovery), the unread chat
/// count (chat) and the Spotlight (spotlight); the stories strip is the
/// stories module's `StoriesRail`, calls start through the calls module.
class HomeModule extends AppModule {
  const HomeModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => GetHomeLikes(sl()))
      ..registerLazySingleton(
        () => GetHomeSpotlight(
          current: sl(),
          settings: sl(),
          bookings: sl(),
          availability: sl(),
        ),
      )
      ..registerFactory(
        () => HomeBloc(
          getMyProfile: sl(),
          watchProfileChanges: sl(),
          getActiveProfiles: sl(),
          setLike: sl(),
          watchDiscoveryChanges: sl(),
          getLikes: sl(),
          getChatUnread: sl(),
          watchChatChanges: sl(),
          getSpotlight: sl(),
          watchSpotlightChanges: sl(),
          getMemberDetail: sl(),
          setMemberInterested: sl(),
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
        // The account the gate already holds picks the skeleton shown
        // while the profile loads.
        child: HomePage(
          skeletonHint: HomeSkeletonHint.fromAccount(
            sl<AuthGateBloc>().state.account,
          ),
        ),
      ),
    ),
  ];
}
