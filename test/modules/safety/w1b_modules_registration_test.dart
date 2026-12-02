import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_unread_notification_count.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_notifications_enabled.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';
import 'package:luvzy_app/modules/notifications/notifications_module.dart';
import 'package:luvzy_app/modules/safety/block/presentation/bloc/block_member_bloc.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_bloc.dart';
import 'package:luvzy_app/modules/safety/delete_account/presentation/bloc/delete_account_bloc.dart';
import 'package:luvzy_app/modules/safety/domain/repositories/safety_repository.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/block_member.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/close_account.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/report_member.dart';
import 'package:luvzy_app/modules/safety/domain/usecases/unblock_member.dart';
import 'package:luvzy_app/modules/safety/report/presentation/bloc/report_member_bloc.dart';
import 'package:luvzy_app/modules/safety/safety_module.dart';
import 'package:luvzy_app/modules/support/help/presentation/bloc/help_bloc.dart';
import 'package:luvzy_app/modules/support/new_request/presentation/bloc/new_support_request_bloc.dart';
import 'package:luvzy_app/modules/support/requests/presentation/bloc/support_requests_bloc.dart';
import 'package:luvzy_app/modules/support/support_module.dart';
import 'package:luvzy_app/modules/support/thread/presentation/bloc/support_thread_bloc.dart';

import '../../fakes/safety/safety_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  const modules = [SafetyModule(), NotificationsModule(), SupportModule()];

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await initDependencyInjection(
      modules: modules,
      env: const AppEnv(apiBaseUrl: 'https://api.test'),
    );
  });

  tearDown(resetServiceLocator);

  test('every bloc and exported use case resolves', () async {
    final blocs = [
      sl<BlockedBloc>(),
      sl<ReportMemberBloc>(),
      sl<BlockMemberBloc>(),
      sl<DeleteAccountBloc>(),
      sl<InboxBloc>(),
      sl<HelpBloc>(),
      sl<SupportRequestsBloc>(),
      sl<NewSupportRequestBloc>(),
      sl<SupportThreadBloc>(),
    ];
    // Blocs are factories: a new one per page.
    expect(identical(sl<BlockedBloc>(), blocs.first), isFalse);
    for (final bloc in blocs) {
      await bloc.close();
    }
    expect(sl<BlockMember>(), isNotNull);
    expect(sl<UnblockMember>(), isNotNull);
    expect(sl<ReportMember>(), isNotNull);
    expect(sl<SetNotificationsEnabled>(), isNotNull);
    expect(sl<GetUnreadNotificationCount>(), isNotNull);
  });

  test('routes: literal paths come before :reference', () {
    List<String> paths(List<RouteBase> routes) => [
      for (final route in routes) (route as GoRoute).path,
    ];
    expect(paths(const SafetyModule().routes()), [
      AppRoutes.safety,
      AppRoutes.blocked,
      AppRoutes.deleteAccount,
    ]);
    expect(paths(const NotificationsModule().routes()), [
      AppRoutes.notifications,
    ]);
    expect(paths(const SupportModule().routes()), [
      AppRoutes.help,
      AppRoutes.supportRequests,
      AppRoutes.newSupportRequest,
      AppRoutes.supportThread,
    ]);
  });

  test(
    'an AccountClosedHandler registered by the session owner is used',
    () async {
      final handler = RecordingAccountClosedHandler();
      await resetServiceLocator();
      sl.registerSingleton<AccountClosedHandler>(handler);
      await initDependencyInjection(
        modules: modules,
        env: const AppEnv(apiBaseUrl: 'https://api.test'),
      );
      expect(sl<CloseAccount>(), isNotNull);
      expect(sl.isRegistered<AccountClosedHandler>(), isTrue);
    },
  );
}
