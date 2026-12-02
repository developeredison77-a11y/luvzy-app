import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/notifications/data/datasources/notifications_remote_data_source.dart';
import 'package:luvzy_app/modules/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_notifications_enabled.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_profile_changes.dart';
import 'package:luvzy_app/modules/settings/settings/presentation/bloc/settings_bloc.dart';

import '../profile/profile_kit.dart';
import '../support/module_test_kit.dart';

/// The settings module wired over [kit]'s fake API and realtime hub, with
/// the real auth, profile and notifications repositories behind it.
class SettingsKit {
  SettingsKit(this.kit) : profile = ProfileKit(kit) {
    notifications = NotificationsRepositoryImpl(
      NotificationsRemoteDataSource(kit.api),
      kit.hub,
    );
  }

  final ModuleTestKit kit;
  final ProfileKit profile;
  late final NotificationsRepositoryImpl notifications;

  SettingsBloc bloc() => SettingsBloc(
    getCurrentAccount: GetCurrentAccount(profile.auth),
    getMyProfile: profile.getMyProfile,
    setNotificationsEnabled: SetNotificationsEnabled(notifications),
    setPresence: SetPresence(profile.repository),
    signOut: SignOut(profile.auth),
    watchAccountChanges: WatchAccountChanges(profile.auth),
    watchProfileChanges: WatchProfileChanges(profile.repository),
    watchPresence: WatchPresence(profile.repository),
  );

  Future<void> dispose() => profile.dispose();
}

/// `GET /auth/me` answer for a member with notifications [notifications].
Map<String, Object?> settingsAccountJson({
  String role = 'girl',
  bool notifications = true,
}) {
  final json = accountJson(role: role);
  (json['user']! as Map<String, Object?>)['notifications_enabled'] =
      notifications;
  return json;
}

/// Routes of a signed-in member with the settings page's reads answered.
void settingsRoutes(
  ModuleTestKit kit, {
  String role = 'girl',
  bool notifications = true,
  bool online = true,
}) {
  kit.adapter
    ..reply(
      'GET',
      '/auth/me',
      200,
      settingsAccountJson(role: role, notifications: notifications),
    )
    ..reply('GET', '/home', 200, homeJson(online: online));
}
