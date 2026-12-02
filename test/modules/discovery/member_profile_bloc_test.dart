import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_member_detail.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_interaction.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_bloc.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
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
        'interest_sent': true,
      })
      ..reply('PUT', '/home/interactions/7', 403, {'message': 'Not allowed.'});
    final loaded = bloc.stream.firstWhere((s) => s is MemberProfileLoaded);
    bloc.add(const MemberProfileStarted());
    final initial = await loaded as MemberProfileLoaded;
    expect(initial.liked, isFalse);
    expect(initial.interested, isTrue);
    final rejected = bloc.stream.firstWhere(
      (s) => s is MemberProfileActionFailed,
    );
    bloc.add(const MemberProfileLikeToggled());
    final failed = await rejected as MemberProfileActionFailed;
    expect(failed.liked, isFalse);
    expect(failed.interested, isTrue);
    expect(failed.failure.serverMessage, 'Not allowed.');
    expect(kit.adapter.sent('PUT', '/home/interactions/7').single.json, {
      'type': 'like',
      'active': true,
    });
  });
  test(
    'reopening follows server state; older response preserves local change',
    () async {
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
          'following': true,
        })
        ..reply('PUT', '/home/interactions/7', 200, {'active': false});
      final loaded = bloc.stream.firstWhere((s) => s is MemberProfileLoaded);
      bloc.add(const MemberProfileStarted());
      expect((await loaded as MemberProfileLoaded).following, isTrue);
      final saved = bloc.stream.firstWhere((s) => s is MemberProfileNotice);
      bloc.add(const MemberProfileFollowToggled());
      expect((await saved as MemberProfileNotice).following, isFalse);
      expect(kit.adapter.sent('PUT', '/home/interactions/7').single.json, {
        'type': 'follow',
        'active': false,
      });
      kit.adapter.reply('GET', '/home/profiles/7', 200, {
        'data': {'id': 7, 'name': 'Mira'},
        'liked': false,
        'interest_sent': false,
      });
      final done = Completer<void>();
      bloc.add(MemberProfileRefreshRequested(done: done));
      await done.future;
      expect((bloc.state as MemberProfileLoaded).following, isFalse);
      kit.adapter.reply('PUT', '/home/interactions/7', 403, {
        'message': 'Not allowed.',
      });
      final rejected = bloc.stream.firstWhere(
        (s) => s is MemberProfileActionFailed,
      );
      bloc.add(const MemberProfileFollowToggled());
      expect((await rejected as MemberProfileActionFailed).following, isFalse);
    },
  );

  test('stale refresh cannot overwrite a newer follow toggle', () async {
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
    final initialJson = {
      'data': {'id': 7, 'name': 'Mira'},
      'liked': false,
      'interest_sent': false,
      'following': false,
    };
    kit.adapter
      ..reply('GET', '/home/profiles/7', 200, initialJson)
      ..reply('PUT', '/home/interactions/7', 200, {'active': true});
    final loaded = bloc.stream.firstWhere((s) => s is MemberProfileLoaded);
    bloc.add(const MemberProfileStarted());
    await loaded;
    final reached = Completer<void>();
    final response = Completer<FakeResponse>();
    kit.adapter.on('GET', '/home/profiles/7', (_) {
      reached.complete();
      return response.future;
    });
    final done = Completer<void>();
    bloc.add(MemberProfileRefreshRequested(done: done));
    await reached.future;
    final saved = bloc.stream.firstWhere((s) => s is MemberProfileNotice);
    bloc.add(const MemberProfileFollowToggled());
    expect((await saved as MemberProfileNotice).following, isTrue);
    response.complete(FakeResponse.json(200, initialJson));
    await done.future;
    expect((bloc.state as MemberProfileLoaded).following, isTrue);
  });
}
