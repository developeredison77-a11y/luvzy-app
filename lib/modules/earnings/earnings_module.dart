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
import 'data/datasources/earnings_remote_data_source.dart';
import 'data/repositories/earnings_repository_impl.dart';
import 'domain/repositories/earnings_repository.dart';
import 'domain/usecases/cancel_withdrawal.dart';
import 'domain/usecases/create_withdrawal.dart';
import 'domain/usecases/get_earnings_chart.dart';
import 'domain/usecases/get_earnings_overview.dart';
import 'domain/usecases/get_earnings_statistics.dart';
import 'domain/usecases/get_earnings_transactions.dart';
import 'domain/usecases/get_payout_account.dart';
import 'domain/usecases/get_withdrawal_eligibility.dart';
import 'domain/usecases/get_withdrawals.dart';
import 'domain/usecases/save_payout_account.dart';
import 'domain/usecases/watch_earnings_changes.dart';
import 'earnings/presentation/bloc/earnings_bloc.dart';
import 'earnings/presentation/bloc/earnings_event.dart';
import 'earnings/presentation/pages/earnings_page.dart';
import 'payout_account/presentation/bloc/payout_account_bloc.dart';
import 'payout_account/presentation/bloc/payout_account_event.dart';
import 'payout_account/presentation/pages/payout_account_page.dart';
import 'withdraw/presentation/bloc/withdraw_bloc.dart';
import 'withdraw/presentation/bloc/withdraw_event.dart';
import 'withdraw/presentation/pages/withdraw_page.dart';

/// Earnings module (paid hosts only): balances, summary, chart, activity,
/// withdrawal requests and the payout account. The pages are also open to a
/// host who has not accepted the current Host Terms yet (the backend and
/// the gate redirect leave `earnings`, `withdraw` and `payoutAccount`
/// open).
///
/// For other modules: `GetEarningsOverview` (balances for the home card)
/// and `WatchEarningsChanges` are registered here.
class EarningsModule extends AppModule {
  const EarningsModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => EarningsRemoteDataSource(sl()))
      ..registerLazySingleton<EarningsRepository>(
        () => EarningsRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetEarningsOverview(sl()))
      ..registerLazySingleton(() => GetEarningsStatistics(sl()))
      ..registerLazySingleton(() => GetEarningsChart(sl()))
      ..registerLazySingleton(() => GetWithdrawalEligibility(sl()))
      ..registerLazySingleton(() => GetEarningsTransactions(sl()))
      ..registerLazySingleton(() => GetWithdrawals(sl()))
      ..registerLazySingleton(() => GetPayoutAccount(sl()))
      ..registerLazySingleton(() => SavePayoutAccount(sl()))
      ..registerLazySingleton(() => CreateWithdrawal(sl()))
      ..registerLazySingleton(() => CancelWithdrawal(sl()))
      ..registerLazySingleton(() => WatchEarningsChanges(sl()))
      ..registerFactory(
        () => EarningsBloc(
          getOverview: sl(),
          getStatistics: sl(),
          getChart: sl(),
          getEligibility: sl(),
          getPayoutAccount: sl(),
          getTransactions: sl(),
          getWithdrawals: sl(),
          cancelWithdrawal: sl(),
          watchChanges: sl(),
        ),
      )
      ..registerFactory(
        () => WithdrawBloc(
          getEligibility: sl(),
          getPayoutAccount: sl(),
          createWithdrawal: sl(),
        ),
      )
      ..registerFactory(
        () => PayoutAccountBloc(getAccount: sl(), saveAccount: sl()),
      );
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      earningsRedirect(sl<AuthGateBloc>().state, state.uri.path);

  @override
  List<RouteBase> routes() => [
    // Literal paths before any parameter route.
    GoRoute(
      path: AppRoutes.earnings,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<EarningsBloc>()..add(const EarningsStarted()),
        child: const EarningsPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.withdraw,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<WithdrawBloc>()..add(const WithdrawStarted()),
        child: const WithdrawPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.payoutAccount,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<PayoutAccountBloc>()..add(const PayoutAccountStarted()),
        child: const PayoutAccountPage(),
      ),
    ),
  ];
}

/// Earnings are for hosts only (as the website): a signed-in member who is
/// not a host is sent home from the earnings, withdraw and payout-account
/// pages. While the account is unknown nothing redirects; the host-terms
/// gate still lets hosts in.
String? earningsRedirect(AuthGateState gate, String path) {
  if (path != AppRoutes.earnings &&
      path != AppRoutes.withdraw &&
      path != AppRoutes.payoutAccount) {
    return null;
  }
  final account = gate.account;
  return account != null && account.role == Account.roleBoy
      ? AppRoutes.home
      : null;
}
