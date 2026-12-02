import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_active_profiles.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_active_profile_interest.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/home/home/presentation/bloc/home_bloc.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/set_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_presence.dart';
import 'package:luvzy_app/modules/profile/domain/usecases/watch_profile_changes.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/get_wallet_summary.dart';
import 'package:luvzy_app/modules/wallet/domain/usecases/watch_wallet_changes.dart';

import '../core/fake_http_adapter.dart';
import '../shell/shell_kit.dart';
import '../stories/stories_kit.dart';
import '../support/module_test_kit.dart';

/// One member online now as `GET /home/active-profiles` sends it.
Map<String, Object?> activeJson(
  String key, {
  int? id,
  String name = 'Ana',
  int? age = 24,
  bool video = true,
  bool audio = true,
  int? videoRate = 9,
  int? audioRate = 15,
  bool interested = false,
}) => {
  'profile_key': key,
  if (id != null) 'id': id,
  'name': name,
  'age': age,
  'photo': null,
  'liked': false,
  'interested': interested,
  'video_call_enabled': video,
  'audio_call_enabled': audio,
  'chat_enabled': true,
  'coins_per_minute_video': videoRate,
  'coins_per_minute_audio': audioRate,
};

/// The Home page wired over [kit]'s fake API and realtime hub: the shell
/// kit's account, wallet and presence server, the real discovery
/// repository, and the stories kit for the rail. The fake server answers
/// from the public fields, so a test changes them and pushes the realtime
/// update that makes the page reload.
class HomeKit {
  HomeKit(this.kit, {String role = 'boy'})
    : shell = ShellKit(kit, role: role),
      stories = StoriesKit(kit) {
    discovery = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    stories.replyStories();
    kit.adapter
      ..on('GET', '/home/active-profiles', (_) {
        if (failActive != null) return failActive!;
        return FakeResponse.json(200, {'data': active, 'online_count': online});
      })
      ..on('PUT', '/home/active-profiles/k1/interest', (request) {
        if (failInterest) {
          return FakeResponse.json(403, {'message': 'Not allowed.'});
        }
        return FakeResponse.json(200, {'active': request.json['active']});
      });
  }

  final ModuleTestKit kit;
  final ShellKit shell;
  final StoriesKit stories;
  late final DiscoveryRepositoryImpl discovery;

  /// The members online now.
  List<Map<String, Object?>> active = [activeJson('k1', id: 9)];
  int online = 7;

  /// When set, the members request answers this instead.
  FakeResponse? failActive;
  bool failInterest = false;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  HomeBloc homeBloc() => HomeBloc(
    getMyProfile: shell.profile.getMyProfile,
    watchProfileChanges: WatchProfileChanges(shell.profile.repository),
    setPresence: SetPresence(shell.profile.repository),
    watchPresence: WatchPresence(shell.profile.repository),
    getActiveProfiles: GetActiveProfiles(discovery),
    setInterest: SetActiveProfileInterest(discovery),
    watchDiscoveryChanges: WatchDiscoveryChanges(discovery),
    getWalletSummary: GetWalletSummary(shell.wallet),
    watchWalletChanges: WatchWalletChanges(shell.wallet),
    watchCallActivity: shell.profile.callActivity,
  );

  StoriesRailBloc railBloc() => stories.railBloc();

  Future<void> dispose() async {
    await stories.dispose();
    await shell.dispose();
  }
}
