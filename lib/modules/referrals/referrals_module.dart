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
import 'data/datasources/referrals_remote_data_source.dart';
import 'data/repositories/referrals_repository_impl.dart';
import 'domain/repositories/referrals_repository.dart';
import 'domain/usecases/get_referral_summary.dart';
import 'domain/usecases/watch_referral_changes.dart';
import 'referrals/presentation/bloc/referrals_bloc.dart';
import 'referrals/presentation/bloc/referrals_event.dart';
import 'referrals/presentation/pages/referrals_page.dart';

/// Referrals module (boys only): the member's invite code, link and QR, and
/// how far each invited friend is toward the reward. Linked from My Profile
/// and the settings links.
class ReferralsModule extends AppModule {
  const ReferralsModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => ReferralsRemoteDataSource(sl()))
      ..registerLazySingleton<ReferralsRepository>(
        () => ReferralsRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetReferralSummary(sl()))
      ..registerLazySingleton(() => WatchReferralChanges(sl()))
      ..registerFactory(
        () => ReferralsBloc(getSummary: sl(), watchChanges: sl()),
      );
  }

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      referralsRedirect(sl<AuthGateBloc>().state, state.uri.path);

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.referrals,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<ReferralsBloc>()..add(const ReferralsStarted()),
        child: const ReferralsPage(),
      ),
    ),
  ];
}

/// Referrals are for boys only: a signed-in host is sent home from the
/// referrals page. While the account is unknown nothing redirects.
String? referralsRedirect(AuthGateState gate, String path) {
  if (path != AppRoutes.referrals) return null;
  final account = gate.account;
  return account != null && account.role == Account.roleGirl
      ? AppRoutes.home
      : null;
}
