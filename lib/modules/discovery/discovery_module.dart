import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/realtime/realtime_hub.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/domain/entities/account.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/discovery_remote_data_source.dart';
import 'data/repositories/discovery_repository_impl.dart';
import 'domain/entities/explore.dart';
import 'domain/entities/member_profile.dart';
import 'domain/repositories/discovery_repository.dart';
import 'domain/usecases/explore_members.dart';
import 'domain/usecases/get_active_profiles.dart';
import 'domain/usecases/get_likes_received.dart';
import 'domain/usecases/get_member_detail.dart';
import 'domain/usecases/set_active_profile_like.dart';
import 'domain/usecases/set_interaction.dart';
import 'domain/usecases/set_member_interested.dart';
import 'domain/usecases/watch_discovery_changes.dart';
import 'domain/usecases/watch_member_presence.dart';
import 'explore/presentation/bloc/explore_bloc.dart';
import 'explore/presentation/bloc/explore_event.dart';
import 'explore/presentation/pages/explore_page.dart';
import 'likes/presentation/bloc/likes_bloc.dart';
import 'likes/presentation/bloc/likes_event.dart';
import 'likes/presentation/pages/likes_page.dart';
import 'matches/presentation/pages/matches_page.dart';
import 'member_profile/presentation/bloc/member_profile_bloc.dart';
import 'member_profile/presentation/bloc/member_profile_event.dart';
import 'member_profile/presentation/pages/member_profile_page.dart';
import 'online/presentation/pages/online_page.dart';

/// Discovery module: Explore (all profiles, filters, online now; also the
/// Discover tab, with `/discover` redirecting to it), the Online now page,
/// member profiles (like, interest, message, call, report, block), liked
/// you and matches.
///
/// Exports for other modules: the use cases [ExploreMembers],
/// [GetLikesReceived], [GetActiveProfiles] (the Home strip),
/// [GetMemberDetail], [SetInteraction], [SetMemberInterested],
/// [SetActiveProfileLike], [WatchDiscoveryChanges] and [WatchMemberPresence].
class DiscoveryModule extends AppModule {
  const DiscoveryModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => DiscoveryRemoteDataSource(sl()))
      ..registerLazySingleton<DiscoveryRepository>(
        () => DiscoveryRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => ExploreMembers(sl()))
      ..registerLazySingleton(() => GetLikesReceived(sl()))
      ..registerLazySingleton(() => GetActiveProfiles(sl()))
      ..registerLazySingleton(() => GetMemberDetail(sl()))
      ..registerLazySingleton(() => SetInteraction(sl()))
      ..registerLazySingleton(() => SetMemberInterested(sl()))
      ..registerLazySingleton(() => SetActiveProfileLike(sl()))
      ..registerLazySingleton(() => WatchDiscoveryChanges(sl()))
      ..registerLazySingleton(() => WatchMemberPresence(sl()))
      ..registerFactoryParam<ExploreBloc, ExploreScope, void>(
        (scope, _) => ExploreBloc(
          scope: scope,
          exploreMembers: sl(),
          setInterested: sl(),
          watchChanges: sl(),
          watchPresence: sl(),
          getCurrentAccount: sl(),
          lifecycle: sl<AppLifecycle>(),
          reopenPending: () => sl<RealtimeHub>().reopenPending,
        ),
      )
      ..registerFactory(
        () => LikesBloc(
          getLikesReceived: sl(),
          watchChanges: sl(),
          watchPresence: sl(),
        ),
      )
      ..registerFactoryParam<MemberProfileBloc, int, MemberProfile?>(
        (id, seed) => MemberProfileBloc(
          memberId: id,
          seed: seed,
          getMemberDetail: sl(),
          setInteraction: sl(),
          getCurrentAccount: sl(),
          watchChanges: sl(),
        ),
      );
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      exploreRedirect(sl<AuthGateBloc>().state, state.uri.path);

  @override
  List<RouteBase> shellRoutes() => [
    // Legacy: Discover is the Explore page, as on the website.
    GoRoute(
      path: AppRoutes.discover,
      redirect: (context, state) => AppRoutes.explore,
    ),
    GoRoute(
      path: AppRoutes.explore,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<ExploreBloc>(param1: ExploreScope.all)
              ..add(const ExploreStarted()),
        child: const ExplorePage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.online,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<ExploreBloc>(param1: ExploreScope.onlineNow)
              ..add(const ExploreStarted()),
        child: const OnlinePage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.likes,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<LikesBloc>()..add(const LikesStarted()),
        child: const LikesPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.matches,
      builder: (context, state) =>
          MatchesPage(createBloc: (scope) => sl<ExploreBloc>(param1: scope)),
    ),
    GoRoute(path: AppRoutes.memberProfile, builder: _memberProfile),
  ];

  /// Full-screen member profile, opened from full-screen pages (a chat
  /// conversation); Back returns to them.
  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.memberProfileFull,
      // Outside the shell there is no Scaffold: give the page one (Material
      // text styles, no yellow underlines) and a back arrow to the chat.
      builder: (context, state) => Scaffold(
        appBar: AppBar(
          leading: BackButton(
            onPressed: () =>
                context.canPop() ? context.pop() : context.go(AppRoutes.home),
          ),
        ),
        body: SafeArea(top: false, child: _memberProfile(context, state)),
      ),
    ),
  ];
}

Widget _memberProfile(BuildContext context, GoRouterState state) {
  final id = int.tryParse(state.pathParameters[AppRoutes.idParam] ?? '');
  final seed = state.extra;
  return BlocProvider(
    create: (_) => sl<MemberProfileBloc>(
      param1: id ?? 0,
      param2: seed is MemberProfile ? seed : null,
    )..add(const MemberProfileStarted()),
    child: const MemberProfilePage(),
  );
}

/// Girls only browse boys and get no Explore (or legacy Discover) page: a
/// signed-in girl is sent home. While the account is unknown nothing
/// redirects.
String? exploreRedirect(AuthGateState gate, String path) {
  if (path != AppRoutes.explore && path != AppRoutes.discover) return null;
  final account = gate.account;
  return account != null && account.role == Account.roleGirl
      ? AppRoutes.home
      : null;
}
