import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/auth/data/datasources/auth_remote_data_source.dart';
import 'package:luvzy_app/modules/auth/data/repositories/auth_repository_impl.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/discovery/active_members/presentation/bloc/active_members_bloc.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/discover/presentation/bloc/discover_bloc.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/member_profile.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/explore_members.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_active_profiles.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_likes_received.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_member_detail.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_active_profile_interest.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_interaction.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_member_interested.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_bloc.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_bloc.dart';

import '../support/module_test_kit.dart';

/// The discovery module wired over [kit]'s fake API and realtime hub. The
/// viewer is a [role] account (`GET /auth/me` answers it).
class DiscoveryKit {
  DiscoveryKit(this.kit, {this.role = 'boy'}) {
    kit.adapter.reply('GET', '/auth/me', 200, {
      'user': {
        'id': 99,
        'name': 'Viewer',
        'email': null,
        'profile_type': role,
        'date_of_birth': '1995-01-01',
        'city': 'Pune',
        'photo': null,
        'notifications_enabled': true,
      },
    });
    auth = AuthRepositoryImpl(
      remote: AuthRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
    repository = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    getCurrentAccount = GetCurrentAccount(auth);
  }

  final ModuleTestKit kit;
  final String role;
  late final AuthRepositoryImpl auth;
  late final DiscoveryRepositoryImpl repository;
  late final GetCurrentAccount getCurrentAccount;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  ExploreMembers get exploreMembers => ExploreMembers(repository);
  SetInteraction get setInteraction => SetInteraction(repository);

  ExploreBloc exploreBloc([ExploreScope scope = ExploreScope.all]) =>
      ExploreBloc(
        scope: scope,
        exploreMembers: exploreMembers,
        setInterested: SetMemberInterested(repository),
        getCurrentAccount: getCurrentAccount,
        watchChanges: WatchDiscoveryChanges(repository),
      );

  DiscoverBloc discoverBloc() => DiscoverBloc(
    exploreMembers: exploreMembers,
    setInteraction: setInteraction,
    getCurrentAccount: getCurrentAccount,
    watchChanges: WatchDiscoveryChanges(repository),
  );

  LikesBloc likesBloc() => LikesBloc(
    getLikesReceived: GetLikesReceived(repository),
    watchChanges: WatchDiscoveryChanges(repository),
  );

  MemberProfileBloc memberBloc(int id, {MemberProfile? seed}) =>
      MemberProfileBloc(
        memberId: id,
        seed: seed,
        getMemberDetail: GetMemberDetail(repository),
        setInteraction: setInteraction,
        getCurrentAccount: getCurrentAccount,
        watchChanges: WatchDiscoveryChanges(repository),
      );

  ActiveMembersBloc activeBloc() => ActiveMembersBloc(
    getActiveProfiles: GetActiveProfiles(repository),
    setInterest: SetActiveProfileInterest(repository),
    watchChanges: WatchDiscoveryChanges(repository),
  );

  Future<void> dispose() => auth.dispose();
}

/// An explore/likes/detail member as the API sends it.
Map<String, Object?> memberJson(
  int id,
  String name, {
  String city = 'Pune',
  List<String>? actions = const ['video', 'audio', 'chat'],
  String role = 'girl',
  bool online = false,
  bool? liked,
  bool? interestSent,
}) => {
  'id': id,
  'name': name,
  'age': 26,
  'city': city,
  'bio': '$name loves long walks.',
  'work': 'Designer',
  'interests': ['Music', 'Travel'],
  'photo': null,
  'role': role,
  'online': online,
  'verified': true,
  'is_paid_host': false,
  'available_actions': actions,
  'video_coins_per_minute': 40,
  'audio_coins_per_minute': 20,
  'liked': ?liked,
  'interest_sent': ?interestSent,
};

Map<String, Object?> pageJson(
  List<Map<String, Object?>> items, {
  int page = 1,
  int last = 1,
  int? total,
}) => {
  'data': items,
  'meta': {
    'current_page': page,
    'last_page': last,
    'total': total ?? items.length,
  },
  'filters': {
    'cities': ['Kochi', 'Pune'],
    'interests': ['Music', 'Travel'],
  },
};

/// A `likes-received` entry.
Map<String, Object?> likeJson(
  int id,
  String name, {
  bool likedYou = true,
  bool interestedInYou = false,
  bool likedBack = false,
  String? receivedAt = '2026-11-19T06:30:00+00:00',
}) => {
  ...memberJson(id, name),
  'liked_you': likedYou,
  'interested_in_you': interestedInYou,
  'liked_back': likedBack,
  'received_at': receivedAt,
};
