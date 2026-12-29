import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/dio_api_client.dart' show clientPlatformName;
import '../../core/composition/app_module.dart';
import '../../core/config/app_env.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../../core/composition/session_hooks.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/wallet_remote_data_source.dart';
import 'data/repositories/wallet_repository_impl.dart';
import 'data/services/channel_play_billing.dart';
import 'data/services/play_user_choice_billing.dart';
import 'data/services/plugin_razorpay_gateway.dart';
import 'data/services/sideload_test_billing.dart';
import 'domain/repositories/wallet_repository.dart';
import 'domain/services/alternative_billing.dart';
import 'domain/services/play_billing.dart';
import 'domain/services/play_billing_flags.dart';
import 'domain/services/play_recovery_coordinator.dart';
import 'domain/services/razorpay_gateway.dart';
import 'domain/usecases/create_coin_order.dart';
import 'domain/usecases/create_play_order.dart';
import 'domain/usecases/get_coin_order.dart';
import 'domain/usecases/get_coin_packages.dart';
import 'domain/usecases/get_wallet_orders.dart';
import 'domain/usecases/get_wallet_summary.dart';
import 'domain/usecases/get_wallet_transactions.dart';
import 'domain/usecases/query_play_products.dart';
import 'domain/usecases/recover_play_purchases.dart';
import 'domain/usecases/report_coin_order_failure.dart';
import 'domain/usecases/verify_coin_order.dart';
import 'domain/usecases/verify_play_purchase.dart';
import 'domain/usecases/watch_wallet_changes.dart';
import 'purchase/presentation/bloc/purchase_bloc.dart';
import 'wallet/presentation/bloc/wallet_bloc.dart';
import 'wallet/presentation/bloc/wallet_event.dart';
import 'wallet/presentation/pages/wallet_page.dart';

/// Wallet module: the coin balance, server-driven coin packs, the coin
/// ledger, the coin purchase history and the Razorpay purchase flow (off
/// unless `.env` sets `LUVZY_RAZORPAY_CHECKOUT=true`; the server may
/// withhold it per platform too).
///
/// For other modules: the use cases `GetWalletSummary` (balance) and
/// `WatchWalletChanges` (refresh trigger) are registered here; calls and
/// chat open the page with `AppRoutes.wallet`. Hosts (girls) are sent to
/// `AppRoutes.hostPlans` instead, like the website.
class WalletModule extends AppModule {
  const WalletModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => WalletRemoteDataSource(sl()))
      ..registerLazySingleton<WalletRepository>(
        () => WalletRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton<RazorpayGateway>(
        () => sl<AppEnv>().razorpayCheckoutEnabled
            ? PluginRazorpayGateway()
            : const DisabledRazorpayGateway(),
        dispose: (gateway) => gateway.dispose(),
      )
      ..registerLazySingleton(
        () => PlayBillingServerFlags(playSupported: _playSupported(sl)),
      )
      ..registerLazySingleton(PlayPurchaseActivity.new)
      ..registerLazySingleton<PlayBilling>(ChannelPlayBilling.new)
      ..registerLazySingleton<AlternativeBillingChoice>(() {
        final env = sl<AppEnv>();
        final fallback = alternativeBillingFor(env);
        // Android sells through Google Play unless this is a sideloaded
        // Razorpay test build. Without the server's play_billing flag the
        // purchase bloc never starts a Play order, so Razorpay-only
        // servers behave as before.
        if (defaultTargetPlatform != TargetPlatform.android ||
            fallback is SideloadTestBilling) {
          return fallback;
        }
        final flags = sl<PlayBillingServerFlags>();
        return PlayUserChoiceBilling(
          sl<PlayBilling>(),
          userChoiceEnabled: () =>
              _userChoiceBuild(env) && flags.alternativeBilling,
          activity: sl<PlayPurchaseActivity>(),
        );
      })
      ..registerLazySingleton(() => GetWalletSummary(sl()))
      ..registerLazySingleton(() => GetCoinPackages(sl()))
      ..registerLazySingleton(() => GetWalletTransactions(sl()))
      ..registerLazySingleton(() => GetWalletOrders(sl()))
      ..registerLazySingleton(() => CreateCoinOrder(sl()))
      ..registerLazySingleton(() => VerifyCoinOrder(sl()))
      ..registerLazySingleton(() => CreatePlayOrder(sl()))
      ..registerLazySingleton(() => VerifyPlayPurchase(sl()))
      ..registerLazySingleton(
        () => RecoverPlayPurchases(
          sl(),
          sl(),
          userChoiceEnabled: () => _userChoice(sl),
        ),
      )
      ..registerLazySingleton(
        () => QueryPlayProducts(sl(), userChoiceEnabled: () => _userChoice(sl)),
      )
      ..registerLazySingleton(
        () => PlayRecoveryCoordinator(
          recover: sl(),
          activity: sl(),
          platformName: clientPlatformName,
          // Opened only once recovery is on (Android, Play sells, account
          // known): other builds have no native handler for the channel.
          playEvents: () => sl<PlayBilling>().events,
          foreground: sl<AppLifecycle>().changes,
          flags: sl(),
        ),
        dispose: (coordinator) => coordinator.dispose(),
      )
      ..registerLazySingleton(() => ReportCoinOrderFailure(sl()))
      ..registerLazySingleton(() => GetCoinOrder(sl()))
      ..registerLazySingleton(() => WatchWalletChanges(sl()))
      ..registerFactory(
        () => WalletBloc(
          getSummary: sl(),
          getPackages: sl(),
          getTransactions: sl(),
          getOrders: sl(),
          watchChanges: sl(),
          watchCallActivity: sl(),
          // A sideloaded Razorpay test build never touches Play.
          recovery: _playSupported(sl) ? sl() : null,
          queryPlayProducts: _playSupported(sl) ? sl() : null,
        ),
      )
      ..registerFactory(
        () => PurchaseBloc(
          checkoutEnabled: sl<AppEnv>().razorpayCheckoutEnabled,
          gateway: sl(),
          billing: sl(),
          createOrder: sl(),
          verifyOrder: sl(),
          reportFailure: sl(),
          getOrder: sl(),
          createPlayOrder: sl(),
          verifyPlayPurchase: sl(),
          serverFlags: sl(),
          userChoiceBilling: _userChoiceBuild(sl<AppEnv>()),
          recovery: sl(),
          // A sideloaded Razorpay test build never buys through Play.
          playSupported: _playSupported(sl),
        ),
      );
  }

  @override
  Future<void> onSessionStarted(SessionContext session) async {
    final recovery = sl<PlayRecoveryCoordinator>();
    // Another member on the same app run: nothing of the last one carries on.
    if (recovery.bindUser(session.userId)) {
      sl<PlayBillingServerFlags>().alternativeBilling = false;
    }
    recovery.start();
  }

  @override
  Future<void> onSessionEnded() async {
    sl<PlayRecoveryCoordinator>().reset();
    sl<PlayBillingServerFlags>().alternativeBilling = false;
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) {
    if (state.uri.path != AppRoutes.wallet) return null;
    // Hosts do not buy coins; they choose a host plan (as the website).
    final account = sl<AuthGateBloc>().state.account;
    return account != null && account.isGirl ? AppRoutes.hostPlans : null;
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.wallet,
      builder: (context, state) => MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => sl<WalletBloc>()..add(const WalletStarted()),
          ),
          BlocProvider(create: (_) => sl<PurchaseBloc>()),
        ],
        child: WalletPage(
          checkoutEnabled: sl<AppEnv>().razorpayCheckoutEnabled,
          playSupported: _playSupported(sl),
          playExpected: sl<PlayBillingServerFlags>().playBillingEnabled,
        ),
      ),
    ),
  ];
}

/// Whether this build may buy through Play: not a sideloaded Razorpay test
/// build.
bool _playSupported(GetIt sl) =>
    alternativeBillingFor(sl<AppEnv>()) is! SideloadTestBilling;

/// Whether Play connects with the user choice dialog: the same rule the
/// purchase flow uses, so recovery never rebuilds the billing client.
bool _userChoice(GetIt sl) =>
    _userChoiceBuild(sl<AppEnv>()) &&
    sl<PlayBillingServerFlags>().alternativeBilling;

/// The build's user choice switch. It also needs the Razorpay lock open: a
/// build that cannot open Checkout must never show a dialog that dead-ends.
bool _userChoiceBuild(AppEnv env) =>
    env.userChoiceBilling && env.razorpayCheckoutEnabled;
