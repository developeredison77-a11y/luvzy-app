import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/app_lifecycle.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/navigation/app_navigator.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import '../safety/domain/repositories/safety_repository.dart';
import 'data/datasources/auth_remote_data_source.dart';
import 'data/datasources/session_id_store.dart';
import 'data/repositories/auth_repository_impl.dart';
import 'account_locked/presentation/bloc/account_locked_bloc.dart';
import 'account_locked/presentation/bloc/account_locked_event.dart';
import 'account_locked/presentation/pages/deactivated_account_page.dart';
import 'account_locked/presentation/pages/unverified_account_page.dart';
import 'age_gate/presentation/bloc/age_gate_bloc.dart';
import 'age_gate/presentation/pages/age_restricted_page.dart';
import 'age_gate/presentation/pages/confirm_date_of_birth_page.dart';
import 'domain/repositories/auth_repository.dart';
import 'domain/usecases/confirm_date_of_birth.dart';
import 'domain/usecases/end_session.dart';
import 'domain/usecases/get_current_account.dart';
import 'domain/usecases/get_session_id.dart';
import 'domain/usecases/refresh_session.dart';
import 'domain/usecases/register_account.dart';
import 'domain/usecases/request_otp.dart';
import 'domain/usecases/restore_session.dart';
import 'domain/usecases/sign_out.dart';
import 'domain/usecases/verify_otp.dart';
import 'domain/usecases/watch_session.dart';
import 'gate/gate_redirect.dart';
import 'gate/presentation/bloc/auth_gate_bloc.dart';
import 'gate/presentation/bloc/auth_gate_event.dart';
import 'gate/presentation/widgets/auth_gate_listener.dart';
import 'login/presentation/bloc/login_bloc.dart';
import 'login/presentation/pages/login_page.dart';
import 'otp/presentation/bloc/otp_bloc.dart';
import 'otp/presentation/pages/otp_page.dart';
import 'register/presentation/bloc/register_bloc.dart';
import 'register/presentation/pages/register_page.dart';
import 'setup/presentation/bloc/setup_bloc.dart';
import 'setup/presentation/pages/setup_page.dart';
import 'verification_pending/presentation/bloc/verification_pending_bloc.dart';
import 'verification_pending/presentation/bloc/verification_pending_event.dart';
import 'verification_pending/presentation/pages/verification_pending_page.dart';
import 'welcome/presentation/pages/welcome_page.dart';

/// Sign-in (welcome, mobile OTP, phone link, registration, first-profile
/// setup), the verification waiting page, the deactivated and unverified
/// lock pages and the app-scoped auth gate.
///
/// Other modules use [SignOut], [GetSessionId], [GetCurrentAccount], [RefreshSession] and
/// [EndSession] from `domain/usecases/`.
class AuthModule extends AppModule {
  const AuthModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => AuthRemoteDataSource(sl()))
      ..registerLazySingleton<AuthRepository>(
        () =>
            AuthRepositoryImpl(remote: sl(), realtime: sl(), sessionIds: sl()),
        dispose: (repository) =>
            repository is AuthRepositoryImpl ? repository.dispose() : null,
      )
      ..registerLazySingleton(() => RestoreSession(sl()))
      ..registerLazySingleton(() => SessionIdStore(sl()))
      ..registerLazySingleton(() => GetCurrentAccount(sl()))
      ..registerLazySingleton(() => GetSessionId(sl()))
      ..registerLazySingleton(() => RefreshSession(sl()))
      ..registerLazySingleton(
        () => SignOut(
          sl(),
          callInProgress: () => sl<CallActivity>().isInProgress,
        ),
      )
      ..registerLazySingleton(() => EndSession(sl()))
      // Safety calls it after the account was deleted (its token is
      // already cleared): signed out with the server's message.
      ..registerLazySingleton<AccountClosedHandler>(() => sl<EndSession>())
      ..registerLazySingleton(() => WatchSessionChanges(sl()))
      ..registerLazySingleton(() => WatchAccountChanges(sl()))
      ..registerLazySingleton(() => RequestLoginOtp(sl()))
      ..registerLazySingleton(() => RequestPhoneLinkOtp(sl()))
      ..registerLazySingleton(() => VerifyLoginOtp(sl()))
      ..registerLazySingleton(() => VerifyPhoneLinkOtp(sl()))
      ..registerLazySingleton(() => RegisterAccount(sl()))
      ..registerLazySingleton(() => CompleteProfileSetup(sl()))
      // App-scoped: one gate for the whole app.
      ..registerLazySingleton(
        () => AuthGateBloc(
          restoreSession: sl(),
          refreshSession: sl(),
          watchSessionChanges: sl(),
          watchAccountChanges: sl(),
          hooks: sl(),
          callActivity: () => sl<CallActivity>(),
        ),
        dispose: (bloc) => bloc.close(),
      )
      ..registerLazySingleton(() => ConfirmDateOfBirth(sl()))
      ..registerFactory(
        () => AgeGateBloc(
          confirmDateOfBirth: sl(),
          refreshSession: sl(),
          signOut: sl(),
        ),
      )
      ..registerFactory(
        () => LoginBloc(
          requestLoginOtp: sl(),
          requestPhoneLinkOtp: sl(),
          phoneAuth: sl(),
        ),
      )
      ..registerFactoryParam<OtpBloc, OtpArgs, void>(
        (args, _) => OtpBloc(
          verifyLoginOtp: sl(),
          verifyPhoneLinkOtp: sl(),
          phone: args.phone,
          challengeId: args.challengeId,
          link: args.link,
          phoneAuth: sl(),
        ),
      )
      ..registerFactoryParam<RegisterBloc, RegisterArgs, void>(
        (args, _) => RegisterBloc(
          registerAccount: sl(),
          phone: args.phone,
          challengeId: args.challengeId,
          registrationToken: args.registrationToken,
        ),
      )
      ..registerFactory(() => SetupBloc(completeProfileSetup: sl()))
      ..registerFactory(
        () => VerificationPendingBloc(
          refreshSession: sl(),
          signOut: sl(),
          lifecycle: sl<AppLifecycle>(),
        ),
      )
      ..registerFactory(
        () => AccountLockedBloc(
          refreshSession: sl(),
          signOut: sl(),
          lifecycle: sl<AppLifecycle>(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.welcome,
      builder: (context, state) => const WelcomePage(),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<LoginBloc>(),
        child: LoginPage(
          registration:
              state.uri.queryParameters[LoginPage.intentParam] ==
              LoginPage.registerIntent,
        ),
      ),
    ),
    GoRoute(
      path: AppRoutes.phoneLink,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<LoginBloc>(),
        child: const LoginPage(link: true),
      ),
    ),
    for (final path in const [AppRoutes.otp, AppRoutes.phoneLinkOtp])
      GoRoute(
        path: path,
        // Opened without a code request (for example restored after the
        // app was killed): start again.
        redirect: (context, state) =>
            state.extra is OtpArgs ? null : AppRoutes.login,
        builder: (context, state) {
          final args = state.extra! as OtpArgs;
          return BlocProvider(
            create: (_) => sl<OtpBloc>(param1: args),
            child: OtpPage(args: args),
          );
        },
      ),
    GoRoute(
      path: AppRoutes.register,
      redirect: (context, state) =>
          state.extra is RegisterArgs ? null : LoginPage.registerLocation,
      builder: (context, state) {
        final args = state.extra! as RegisterArgs;
        return BlocProvider(
          create: (_) => sl<RegisterBloc>(param1: args),
          child: RegisterPage(phone: args.phone),
        );
      },
    ),
    GoRoute(
      path: AppRoutes.setup,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<SetupBloc>(),
        child: SetupPage(getCurrentAccount: sl<GetCurrentAccount>()),
      ),
    ),
    GoRoute(
      path: AppRoutes.verificationPending,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<VerificationPendingBloc>()
              ..add(const VerificationPendingStarted()),
        child: const VerificationPendingPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.accountDeactivated,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<AccountLockedBloc>()..add(const AccountLockedStarted()),
        child: const DeactivatedAccountPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.accountUnverified,
      builder: (context, state) => BlocProvider(
        create: (_) =>
            sl<AccountLockedBloc>()..add(const AccountLockedStarted()),
        child: const UnverifiedAccountPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.confirmDateOfBirth,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<AgeGateBloc>(),
        child: const ConfirmDateOfBirthPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.ageRestricted,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<AgeGateBloc>(),
        child: const AgeRestrictedPage(),
      ),
    ),
  ];

  @override
  List<BlocProvider> rootProviders() => [
    BlocProvider<AuthGateBloc>.value(
      value: sl<AuthGateBloc>()..add(const AuthGateStarted()),
    ),
  ];

  @override
  Widget wrapApp(Widget child, AppNavigator navigator) =>
      AuthGateListener(navigator: navigator, child: child);

  @override
  String? redirect(BuildContext context, GoRouterState state) =>
      gateRedirect(sl<AuthGateBloc>().state, state.uri.path);
}
