import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/lifecycle/call_activity.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'settings/presentation/bloc/settings_bloc.dart';
import 'settings/presentation/bloc/settings_event.dart';
import 'settings/presentation/pages/settings_page.dart';

/// The settings page: notifications, presence and communication (girls), help and legal links
/// and sign out. It has no data layer of its own: it uses the auth,
/// notifications and profile use cases, resolved when the page opens.
class SettingsModule extends AppModule {
  const SettingsModule();

  @override
  void register(GetIt sl) {
    sl.registerFactory(
      () => SettingsBloc(
        getCurrentAccount: sl(),
        getMyProfile: sl(),
        setNotificationsEnabled: sl(),
        setPromotionalNotificationsEnabled: sl(),
        setOfflineAlertsEnabled: sl(),
        getNotificationPreferences: sl(),
        setPresence: sl(),
        setCommunicationSettings: sl(),
        signOut: sl(),
        watchAccountChanges: sl(),
        watchProfileChanges: sl(),
        watchPresence: sl(),
        callInProgress: () => sl<CallActivity>().isInProgress,
        callInProgressChanges: sl<CallActivity>().changes,
      ),
    );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.settings,
      builder: (context, state) => BlocProvider(
        create: (_) => sl<SettingsBloc>()..add(const SettingsStarted()),
        child: const SettingsPage(),
      ),
    ),
  ];
}
