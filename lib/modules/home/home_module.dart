import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../core/composition/app_module.dart';
import '../../core/config/app_env.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/realtime/realtime_hub.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import '../stories/rail/presentation/bloc/stories_rail_bloc.dart';
import '../stories/rail/presentation/bloc/stories_rail_event.dart';
import '../wallet/domain/services/play_billing_flags.dart';
import '../wallet/purchase/presentation/bloc/purchase_bloc.dart';
import 'domain/usecases/get_home_likes.dart';
import 'domain/usecases/get_home_promo.dart';
import 'domain/usecases/get_home_spotlight.dart';
import 'home/presentation/bloc/home_bloc.dart';
import 'home/presentation/bloc/home_event.dart';
import 'home/presentation/pages/home_page.dart';
import 'home/presentation/widgets/home_skeleton_hint.dart';

/// Home module: the first page of the signed-in shell (`AppRoutes.home`).
///
/// It reads other modules' use cases only: the member's profile (profile),
/// the members online now, likes and interest (discovery), the Spotlight
/// (spotlight) and the promo (coin packs from wallet, plan rates from host
/// plans); the stories strip is the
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
      ..registerLazySingleton(
        () => GetHomePromo(
          wallet: sl(),
          packages: sl(),
          currentPlan: sl(),
          checkoutEnabled: sl<AppEnv>().razorpayCheckoutEnabled,
          platformName: clientPlatformName,
          playFlags: sl(),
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
          getPromo: sl(),
          getSpotlight: sl(),
          watchSpotlightChanges: sl(),
          getMemberDetail: sl(),
          setMemberInterested: sl(),
          lifecycle: sl<AppLifecycle>(),
          reopenPending: () => sl<RealtimeHub>().reopenPending,
          // A sideloaded Razorpay test build never touches Play.
          playSupported: sl<PlayBillingServerFlags>().playSupported,
          queryPlayProducts: sl<PlayBillingServerFlags>().playSupported
              ? sl()
              : null,
        ),
      );
  }

  @override
  List<RouteBase> shellRoutes() => [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) {
        // The account the gate already holds picks the skeleton shown while
        // the profile loads, and lets the promo load beside the sections.
        final hint = HomeSkeletonHint.fromAccount(
          sl<AuthGateBloc>().state.account,
        );
        return MultiBlocProvider(
          providers: [
            BlocProvider(
              create: (_) =>
                  sl<HomeBloc>()..add(HomeStarted(girlHint: hint?.isGirl)),
            ),
            BlocProvider(
              create: (_) =>
                  sl<StoriesRailBloc>()..add(const StoriesRailStarted()),
            ),
            // Buying a coin pack from Home; created on first use (lazy).
            BlocProvider(create: (_) => sl<PurchaseBloc>()),
          ],
          child: HomePage(
            skeletonHint: hint,
            // Razorpay when the build allows it; Android sells through Play
            // only when the server last said so (otherwise Home stays as it
            // was: no skeleton, no extra requests).
            coinPacksOffered:
                sl<AppEnv>().razorpayCheckoutEnabled ||
                (clientPlatformName() == 'android' &&
                    sl<PlayBillingServerFlags>().playSupported &&
                    sl<PlayBillingServerFlags>().playBillingEnabled),
          ),
        );
      },
    ),
  ];
}
