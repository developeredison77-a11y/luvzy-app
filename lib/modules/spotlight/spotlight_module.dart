import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/config/app_env.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/domain/entities/account.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/spotlight_remote_data_source.dart';
import 'data/repositories/spotlight_repository_impl.dart';
import 'domain/repositories/spotlight_repository.dart';
import 'domain/usecases/book_spotlight.dart';
import 'domain/usecases/get_current_spotlight.dart';
import 'domain/usecases/get_spotlight_availability.dart';
import 'domain/usecases/get_spotlight_bookings.dart';
import 'domain/usecases/get_spotlight_settings.dart';
import 'domain/usecases/quote_spotlight.dart';
import 'domain/usecases/watch_spotlight_changes.dart';
import 'spotlight/presentation/bloc/spotlight_bloc.dart';
import 'spotlight/presentation/bloc/spotlight_event.dart';
import 'spotlight/presentation/pages/spotlight_page.dart';

/// Featured Spotlight module: the server's rules and calendar, the server's
/// quote, and booking with coins (spent by the server).
///
/// For other modules (Home): `GetCurrentSpotlight` (today's featured member
/// for this viewer), `GetSpotlightBookings` (the member's booking status)
/// and `GetSpotlightSettings` are registered here.
class SpotlightModule extends AppModule {
  const SpotlightModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => SpotlightRemoteDataSource(sl()))
      ..registerLazySingleton<SpotlightRepository>(
        () => SpotlightRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetSpotlightSettings(sl()))
      ..registerLazySingleton(() => GetSpotlightAvailability(sl()))
      ..registerLazySingleton(() => QuoteSpotlight(sl()))
      ..registerLazySingleton(() => BookSpotlight(sl()))
      ..registerLazySingleton(() => GetSpotlightBookings(sl()))
      ..registerLazySingleton(() => GetCurrentSpotlight(sl()))
      ..registerLazySingleton(() => WatchSpotlightChanges(sl()))
      ..registerFactory(
        () => SpotlightBloc(
          getSettings: sl(),
          getAvailability: sl(),
          quote: sl(),
          book: sl(),
          getBookings: sl(),
          getWalletSummary: sl(),
          watchChanges: sl(),
          checkoutEnabled: sl<AppEnv>().razorpayCheckoutEnabled,
        ),
      );
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      spotlightRedirect(sl<AuthGateBloc>().state, state.uri.path);

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.spotlight,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<SpotlightBloc>()..add(const SpotlightStarted()),
        child: const SpotlightPage(),
      ),
    ),
  ];
}

/// Only boys book a Featured Spotlight (as the website); the LUVZY team picks
/// the featured girls, so a girl is sent home from the Spotlight page. While
/// the account is unknown nothing redirects.
String? spotlightRedirect(AuthGateState gate, String path) {
  if (path != AppRoutes.spotlight) return null;
  final account = gate.account;
  return account != null && account.role == Account.roleGirl
      ? AppRoutes.home
      : null;
}
