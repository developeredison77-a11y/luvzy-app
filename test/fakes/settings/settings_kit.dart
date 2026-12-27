import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/sign_out.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/watch_session.dart';
import 'package:luvzy_app/modules/notifications/data/datasources/notifications_remote_data_source.dart';
import 'package:luvzy_app/modules/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_notification_preferences.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_notifications_enabled.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_offline_alerts_enabled.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_promotional_notifications_enabled.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_communication_settings.dart';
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

  SettingsBloc bloc({
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) => SettingsBloc(
    getCurrentAccount: GetCurrentAccount(profile.auth),
    getMyProfile: profile.getMyProfile,
    setNotificationsEnabled: SetNotificationsEnabled(notifications),
    setPromotionalNotificationsEnabled: SetPromotionalNotificationsEnabled(
      notifications,
    ),
    setOfflineAlertsEnabled: SetOfflineAlertsEnabled(notifications),
    getNotificationPreferences: GetNotificationPreferences(notifications),
    setPresence: SetPresence(profile.repository),
    setCommunicationSettings: SetCommunicationSettings(profile.repository),
    signOut: SignOut(profile.auth),
    watchAccountChanges: WatchAccountChanges(profile.auth),
    watchProfileChanges: WatchProfileChanges(profile.repository),
    watchPresence: WatchPresence(profile.repository),
    callInProgress: callInProgress,
    callInProgressChanges: callInProgressChanges,
  );

  Future<void> dispose() => profile.dispose();
}

/// `GET /auth/me` answer for a member with notifications [notifications].
Map<String, Object?> settingsAccountJson({
  String role = 'girl',
  bool notifications = true,
  bool video = true,
  bool audio = true,
  bool chat = true,
}) {
  final json = accountJson(role: role);
  final user = json['user']! as Map<String, Object?>;
  user['notifications_enabled'] = notifications;
  user['communication'] = role == 'girl'
      ? {
          'video_call_enabled': video,
          'audio_call_enabled': audio,
          'chat_enabled': chat,
        }
      : null;
  return json;
}

/// Routes of a signed-in member with the settings page's reads answered.
void settingsRoutes(
  ModuleTestKit kit, {
  String role = 'girl',
  bool notifications = true,
  bool online = true,
  bool promotional = true,
  bool? offlineAlerts,
  bool video = true,
  bool audio = true,
  bool chat = true,
}) {
  kit.adapter
    ..reply(
      'GET',
      '/auth/me',
      200,
      settingsAccountJson(
        role: role,
        notifications: notifications,
        video: video,
        audio: audio,
        chat: chat,
      ),
    )
    ..reply('GET', '/home', 200, homeJson(online: online))
    ..reply('GET', '/notification-preferences', 200, {
      'notifications_enabled': notifications,
      'promotional_notifications_enabled': promotional,
      if (offlineAlerts != null) 'offline_alerts_enabled': offlineAlerts,
    });
}
