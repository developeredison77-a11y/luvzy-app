import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/chat/data/datasources/chat_remote_data_source.dart';
import 'package:luvzy_app/modules/chat/data/repositories/chat_repository_impl.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/get_chat_unread_count.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/watch_chat_activity.dart';
import 'package:luvzy_app/modules/chat/domain/usecases/watch_chat_changes.dart';
import 'package:luvzy_app/modules/notifications/data/datasources/notifications_remote_data_source.dart';
import 'package:luvzy_app/modules/notifications/data/repositories/notifications_repository_impl.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_unread_notification_count.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/watch_notification_changes.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_auto_offline.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_profile_changes.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/wallet/data/datasources/wallet_remote_data_source.dart';
import 'package:luvzy_app/modules/wallet/data/repositories/wallet_repository_impl.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';

import '../core/fake_http_adapter.dart';
import '../profile/profile_kit.dart';
import '../support/module_test_kit.dart';

/// The shell wired over [kit]'s fake API and realtime hub: the real profile,
/// notifications, chat and wallet repositories (so requests and realtime
/// are the real ones) and the profile kit's scripted call activity.
///
/// The fake server answers from the public fields below, so a test changes a
/// number, then pushes the realtime update that makes the shell reload it.
class ShellKit {
  ShellKit(this.kit, {this.role = 'boy'}) : profile = ProfileKit(kit) {
    notifications = NotificationsRepositoryImpl(
      NotificationsRemoteDataSource(kit.api),
      kit.hub,
    );
    chat = ChatRepositoryImpl(
      remote: ChatRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
    wallet = WalletRepositoryImpl(WalletRemoteDataSource(kit.api), kit.hub);
    _serve();
  }

  final ModuleTestKit kit;
  final ProfileKit profile;

  /// `boy` or `girl`.
  final String role;
  late final NotificationsRepositoryImpl notifications;
  late final ChatRepositoryImpl chat;
  late final WalletRepositoryImpl wallet;

  // What the fake server reports.
  int balance = 610;
  int unreadNotifications = 2;
  int unreadChats = 3;
  bool online = true;

  /// When set, the matching request answers 500.
  bool failBalance = false;
  bool failPresence = false;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  void _serve() {
    kit.adapter
      ..on('GET', '/auth/me', (_) {
        // No photo URL: tests must not load images from the network.
        final json = accountJson(role: role);
        (json['user']! as Map<String, Object?>)['photo'] = null;
        return FakeResponse.json(200, json);
      })
      ..on(
        'GET',
        '/home',
        (_) => FakeResponse.json(200, homeJson(online: online)),
      )
      ..on('GET', '/notifications', (_) {
        return FakeResponse.json(200, {
          'data': <Object?>[],
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'unread_count': unreadNotifications,
          },
        });
      })
      ..on('GET', '/chat/unread-count', (_) {
        return FakeResponse.json(200, {'unread_count': unreadChats});
      })
      ..on('GET', '/wallet', (_) {
        if (failBalance) {
          return FakeResponse.json(500, {'message': 'Wallet is down.'});
        }
        return FakeResponse.json(200, {
          'data': {
            'balance': balance,
            'payments': {'enabled': false},
          },
        });
      })
      ..on('PATCH', '/home/presence', (request) {
        if (failPresence) {
          return FakeResponse.json(500, {'message': 'Presence is down.'});
        }
        online = request.json['online'] == true;
        return FakeResponse.json(200, {'online': online});
      });
  }

  /// Reports chat activity the way the chat module does.
  void reportChat(ChatActivity activity) => chat.reportActivity(activity);

  ShellBloc bloc({
    bool Function()? callInProgress,
    Stream<bool>? callInProgressChanges,
  }) => ShellBloc(
    getMyProfile: profile.getMyProfile,
    watchProfileChanges: WatchProfileChanges(profile.repository),
    setPresence: SetPresence(profile.repository),
    watchPresence: WatchPresence(profile.repository),
    watchAutoOffline: WatchAutoOffline(profile.repository),
    getUnreadNotifications: GetUnreadNotificationCount(notifications),
    watchNotificationChanges: WatchNotificationChanges(notifications),
    getChatUnread: GetChatUnreadCount(chat),
    watchChatChanges: WatchChatChanges(chat),
    watchChatActivity: WatchChatActivity(chat),
    getWalletSummary: GetWalletSummary(wallet),
    watchWalletChanges: WatchWalletChanges(wallet),
    watchCallActivity: profile.callActivity,
    callInProgress: callInProgress,
    callInProgressChanges: callInProgressChanges,
  );

  Future<void> dispose() async {
    await chat.dispose();
    await profile.dispose();
  }
}
