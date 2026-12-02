import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/config/app_env.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'data/datasources/wallet_remote_data_source.dart';
import 'data/repositories/wallet_repository_impl.dart';
import 'data/services/plugin_razorpay_gateway.dart';
import 'data/services/unavailable_alternative_billing.dart';
import 'domain/repositories/wallet_repository.dart';
import 'domain/services/alternative_billing.dart';
import 'domain/services/razorpay_gateway.dart';
import 'domain/usecases/create_coin_order.dart';
import 'domain/usecases/get_coin_order.dart';
import 'domain/usecases/get_coin_packages.dart';
import 'domain/usecases/get_wallet_orders.dart';
import 'domain/usecases/get_wallet_summary.dart';
import 'domain/usecases/get_wallet_transactions.dart';
import 'domain/usecases/report_coin_order_failure.dart';
import 'domain/usecases/verify_coin_order.dart';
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
      ..registerLazySingleton<AlternativeBillingChoice>(
        () => const UnavailableAlternativeBilling(),
      )
      ..registerLazySingleton(() => GetWalletSummary(sl()))
      ..registerLazySingleton(() => GetCoinPackages(sl()))
      ..registerLazySingleton(() => GetWalletTransactions(sl()))
      ..registerLazySingleton(() => GetWalletOrders(sl()))
      ..registerLazySingleton(() => CreateCoinOrder(sl()))
      ..registerLazySingleton(() => VerifyCoinOrder(sl()))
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
        ),
      );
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
        ),
      ),
    ),
  ];
}
