import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/interaction.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/member_profile.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_member_detail.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_interaction.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_bloc.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_state.dart';

import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  test('profile loads server state, and a refused like reverts', () async {
    final kit = ModuleTestKit();
    final profile = ProfileKit(kit);
    profileRoutes(kit);
    final repository = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    final bloc = MemberProfileBloc(
      memberId: 7,
      getMemberDetail: GetMemberDetail(repository),
      setInteraction: SetInteraction(repository),
      getCurrentAccount: GetCurrentAccount(profile.auth),
      watchChanges: WatchDiscoveryChanges(repository),
    );
    addTearDown(() async {
      await bloc.close();
      await profile.dispose();
      await kit.dispose();
    });
    kit.adapter
      ..reply('GET', '/home/profiles/7', 200, {
        'data': {'id': 7, 'name': 'Mira'},
        'liked': false,
        'interest_sent': false,
      })
      ..reply('PUT', '/home/interactions/7', 403, {'message': 'Not allowed.'});
    final loaded = bloc.stream.firstWhere((s) => s is MemberProfileLoaded);
    bloc.add(const MemberProfileStarted());
    final initial = await loaded as MemberProfileLoaded;
    expect(initial.liked, isFalse);
    expect(initial.interested, isFalse);
    final rejected = bloc.stream.firstWhere(
      (s) => s is MemberProfileActionFailed,
    );
    bloc.add(const MemberProfileLikeToggled());
    final failed = await rejected as MemberProfileActionFailed;
    expect(failed.liked, isFalse);
    expect(failed.interested, isFalse);
    expect(failed.failure.serverMessage, 'Not allowed.');
    expect(kit.adapter.sent('PUT', '/home/interactions/7').single.json, {
      'type': 'like',
      'active': true,
    });
  });

  test(
    'a seed that does not know the like keeps the button busy, not "Like"',
    () async {
      final kit = ModuleTestKit();
      final profile = ProfileKit(kit);
      profileRoutes(kit);
      final repository = DiscoveryRepositoryImpl(
        DiscoveryRemoteDataSource(kit.api),
        kit.hub,
      );
      // A Likes card: the list says nothing about the viewer's own like.
      final bloc = MemberProfileBloc(
        memberId: 7,
        getMemberDetail: GetMemberDetail(repository),
        setInteraction: SetInteraction(repository),
        getCurrentAccount: GetCurrentAccount(profile.auth),
        watchChanges: WatchDiscoveryChanges(repository),
        seed: const MemberProfile(id: 7, name: 'Mira'),
      );
      addTearDown(() async {
        await bloc.close();
        await profile.dispose();
        await kit.dispose();
      });
      kit.adapter.reply('GET', '/home/profiles/7', 200, {
        'data': {'id': 7, 'name': 'Mira'},
        'liked': true,
        'interest_sent': false,
      });
      final states = <MemberProfileLoaded>[];
      final settled = bloc.stream
          .where((s) => s is MemberProfileLoaded)
          .cast<MemberProfileLoaded>()
          .map((s) => states..add(s))
          .firstWhere((_) => states.last.pending.isEmpty);
      bloc.add(const MemberProfileStarted());
      await settled;
      expect(states.first.pending, {
        InteractionType.like,
        InteractionType.interest,
      });
      expect(states.last.liked, isTrue);
      expect(states.last.pending, isEmpty);
    },
  );

  test('a seed that knows the like shows it at once', () async {
    final kit = ModuleTestKit();
    final profile = ProfileKit(kit);
    profileRoutes(kit);
    final repository = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    final bloc = MemberProfileBloc(
      memberId: 7,
      getMemberDetail: GetMemberDetail(repository),
      setInteraction: SetInteraction(repository),
      getCurrentAccount: GetCurrentAccount(profile.auth),
      watchChanges: WatchDiscoveryChanges(repository),
      seed: const MemberProfile(id: 7, name: 'Mira', liked: true),
    );
    addTearDown(() async {
      await bloc.close();
      await profile.dispose();
      await kit.dispose();
    });
    kit.adapter.reply('GET', '/home/profiles/7', 200, {
      'data': {'id': 7, 'name': 'Mira'},
      'liked': true,
      'interest_sent': false,
    });
    final first = bloc.stream.firstWhere((s) => s is MemberProfileLoaded);
    bloc.add(const MemberProfileStarted());
    final seeded = await first as MemberProfileLoaded;
    expect(seeded.liked, isTrue);
    expect(seeded.pending, isEmpty);
  });
}
