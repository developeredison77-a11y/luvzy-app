import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/domain/entities/account.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/ratings_remote_data_source.dart';
import 'data/repositories/ratings_repository_impl.dart';
import 'domain/repositories/ratings_repository.dart';
import 'domain/usecases/get_host_ratings.dart';
import 'domain/usecases/watch_ratings_changes.dart';
import 'ratings/presentation/bloc/ratings_bloc.dart';
import 'ratings/presentation/bloc/ratings_event.dart';
import 'ratings/presentation/pages/ratings_page.dart';

/// Ratings module (hosts only): the ratings members gave after calls, with
/// the totals. Members rate a call from the call summary (calls module).
/// Linked from the earnings page and the settings links.
class RatingsModule extends AppModule {
  const RatingsModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => RatingsRemoteDataSource(sl()))
      ..registerLazySingleton<RatingsRepository>(
        () => RatingsRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetHostRatings(sl()))
      ..registerLazySingleton(() => WatchRatingsChanges(sl()))
      ..registerFactory(
        () => RatingsBloc(getRatings: sl(), watchChanges: sl()),
      );
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      ratingsRedirect(sl<AuthGateBloc>().state, state.uri.path);

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.ratings,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<RatingsBloc>()..add(const RatingsStarted()),
        child: const RatingsPage(),
      ),
    ),
  ];
}

/// Ratings are for hosts only: a signed-in member who is not a host is sent
/// home from the ratings page. While the account is unknown nothing
/// redirects.
String? ratingsRedirect(AuthGateState gate, String path) {
  if (path != AppRoutes.ratings) return null;
  final account = gate.account;
  return account != null && account.role == Account.roleBoy
      ? AppRoutes.home
      : null;
}
