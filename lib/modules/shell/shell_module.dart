import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../injection_container.dart';
import '../auth/domain/entities/account.dart';
import '../auth/gate/presentation/bloc/auth_gate_bloc.dart';
import '../auth/gate/presentation/bloc/auth_gate_state.dart';
import 'shell/presentation/bloc/shell_bloc.dart';
import 'shell/presentation/bloc/shell_event.dart';
import 'shell/presentation/pages/shell_page.dart';

/// Shell module: the frame of the signed-in app. It hosts every module's
/// `shellRoutes()` under the header (presence or coin balance,
/// notifications, avatar) and the bottom navigation (Home, Discover,
/// Calls, Chats with its unread badge, Earnings).
///
/// It reads other modules' use cases only: the member's profile and
/// presence (profile), the unread notification count (notifications), the
/// unread chat count and chat activity (chat), the wallet balance (wallet)
/// and call activity (calls).
class ShellModule extends AppModule {
  const ShellModule();

  @override
  void register(GetIt sl) {
    sl.registerFactory(
      () => ShellBloc(
        getMyProfile: sl(),
        watchProfileChanges: sl(),
        setPresence: sl(),
        watchPresence: sl(),
        watchAutoOffline: sl(),
        getUnreadNotifications: sl(),
        watchNotificationChanges: sl(),
        getChatUnread: sl(),
        watchChatChanges: sl(),
        watchChatActivity: sl(),
        getWalletSummary: sl(),
        watchWalletChanges: sl(),
        watchCallActivity: sl(),
        callInProgress: () => sl<CallActivity>().isInProgress,
        callInProgressChanges: sl<CallActivity>().changes,
      ),
    );
  }

  @override
  RouteBase? shell(List<RouteBase> children) => ShellRoute(
    builder: (context, state, child) => BlocProvider(
      create: (_) => sl<ShellBloc>()..add(ShellStarted(roleHint: _roleHint())),
      child: ShellPage(
        location: state.uri.path,
        roleHint: _roleHint(),
        child: child,
      ),
    ),
    routes: children,
  );
}

/// The signed-in account's role from the auth gate, before the profile
/// loads (an empty role means boy, like the profile's); null when the app
/// started offline and the account is not known yet.
String? _roleHint() {
  final account = sl<AuthGateBloc>().state.account;
  if (account == null) return null;
  return account.role.isEmpty ? Account.roleBoy : account.role;
}
