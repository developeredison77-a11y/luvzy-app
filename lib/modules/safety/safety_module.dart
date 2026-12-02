import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'block/presentation/bloc/block_member_bloc.dart';
import 'block/presentation/widgets/block_member_sheet.dart';
import 'blocked/presentation/bloc/blocked_bloc.dart';
import 'blocked/presentation/bloc/blocked_event.dart';
import 'blocked/presentation/pages/blocked_page.dart';
import 'data/datasources/safety_remote_data_source.dart';
import 'data/repositories/safety_repository_impl.dart';
import 'delete_account/presentation/bloc/delete_account_bloc.dart';
import 'delete_account/presentation/pages/delete_account_page.dart';
import 'domain/entities/blocked_member.dart';
import 'domain/repositories/safety_repository.dart';
import 'domain/usecases/block_member.dart';
import 'domain/usecases/close_account.dart';
import 'domain/usecases/get_blocked_members.dart';
import 'domain/usecases/report_member.dart';
import 'domain/usecases/unblock_member.dart';
import 'domain/usecases/watch_safety_changes.dart';
import 'report/presentation/bloc/report_member_bloc.dart';
import 'report/presentation/widgets/report_member_sheet.dart';
import 'safety_center/presentation/pages/safety_center_page.dart';

/// Safety module: safety center, blocked list (full and messages-only
/// blocks), report and block sheets for other modules, account deletion.
///
/// Exports for other modules: the use cases [BlockMember], [UnblockMember],
/// [ReportMember] and the sheets through [SafetySheets].
class SafetyModule extends AppModule {
  const SafetyModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => SafetyRemoteDataSource(sl()))
      ..registerLazySingleton<SafetyRepository>(
        () => SafetyRepositoryImpl(sl(), sl()),
      )
      ..registerLazySingleton(() => GetBlockedMembers(sl()))
      ..registerLazySingleton(() => BlockMember(sl()))
      ..registerLazySingleton(() => UnblockMember(sl()))
      ..registerLazySingleton(() => ReportMember(sl()))
      ..registerLazySingleton(() => WatchSafetyChanges(sl()))
      // The session owner (auth) may register an AccountClosedHandler to
      // end the session after the account is closed.
      ..registerLazySingleton(
        () => CloseAccount(
          sl(),
          onClosed: sl.isRegistered<AccountClosedHandler>()
              ? sl<AccountClosedHandler>()
              : null,
        ),
      )
      ..registerFactory(
        () => BlockedBloc(
          getBlockedMembers: sl(),
          unblockMember: sl(),
          watchSafetyChanges: sl(),
        ),
      )
      ..registerFactory(() => ReportMemberBloc(reportMember: sl()))
      ..registerFactory(() => BlockMemberBloc(blockMember: sl()))
      ..registerFactory(() => DeleteAccountBloc(closeAccount: sl()));
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.safety,
      builder: (context, state) => const SafetyCenterPage(),
    ),
    GoRoute(
      path: AppRoutes.blocked,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<BlockedBloc>()..add(const BlockedStarted()),
        child: const BlockedPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.deleteAccount,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<DeleteAccountBloc>(),
        child: const DeleteAccountPage(),
      ),
    ),
  ];
}

/// The report and block sheets, for any module's pages (profile, chat,
/// stories). Each call gets a fresh bloc that closes with the sheet.
abstract final class SafetySheets {
  /// Report [target]; null when the sheet was closed without sending.
  static Future<ReportOutcome?> report(
    BuildContext context,
    ReportTarget target,
  ) => showReportMemberSheet(
    context,
    bloc: sl<ReportMemberBloc>(),
    target: target,
  );

  /// Block [target]; the scope used, or null when cancelled.
  static Future<BlockScope?> block(BuildContext context, BlockTarget target) =>
      showBlockMemberSheet(
        context,
        bloc: sl<BlockMemberBloc>(),
        target: target,
      );
}
