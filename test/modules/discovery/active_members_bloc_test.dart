import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/active_members/presentation/bloc/active_members_bloc.dart';
import 'package:luvzy_app/modules/discovery/active_members/presentation/bloc/active_members_event.dart';
import 'package:luvzy_app/modules/discovery/active_members/presentation/bloc/active_members_state.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/get_active_profiles.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_active_profile_interest.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  test(
    'active member interest succeeds and a refused withdrawal reverts',
    () async {
      final kit = ModuleTestKit();
      final repository = DiscoveryRepositoryImpl(
        DiscoveryRemoteDataSource(kit.api),
        kit.hub,
      );
      final bloc = ActiveMembersBloc(
        getActiveProfiles: GetActiveProfiles(repository),
        setInterest: SetActiveProfileInterest(repository),
        watchChanges: WatchDiscoveryChanges(repository),
      );
      addTearDown(() async {
        await bloc.close();
        await kit.dispose();
      });
      kit.adapter
        ..reply('GET', '/home/active-profiles', 200, {
          'data': [
            {
              'profile_key': 'abc',
              'id': 7,
              'name': 'Mira',
              'interested': false,
            },
          ],
          'online_count': 3,
        })
        ..reply('PUT', '/home/active-profiles/abc/interest', 200, {
          'active': true,
        });
      final loaded = bloc.stream.firstWhere((s) => s is ActiveMembersLoaded);
      bloc.add(const ActiveMembersStarted());
      final initial = await loaded as ActiveMembersLoaded;
      expect(initial.online, 3);
      // The Calls list is not capped.
      expect(
        kit.adapter
            .sent('GET', '/home/active-profiles')
            .single
            .uri
            .queryParameters
            .containsKey('limit'),
        isFalse,
      );
      final saved = bloc.stream.firstWhere(
        (s) => s is ActiveMembersInterestSet,
      );
      bloc.add(ActiveMembersInterestToggled(initial.profiles.single));
      final updated = await saved as ActiveMembersInterestSet;
      expect(updated.profiles.single.interested, isTrue);
      expect(
        kit.adapter
            .sent('PUT', '/home/active-profiles/abc/interest')
            .single
            .json,
        {'active': true},
      );
      kit.adapter.reply('PUT', '/home/active-profiles/abc/interest', 403, {
        'message': 'Not allowed.',
      });
      final rejected = bloc.stream.firstWhere(
        (s) => s is ActiveMembersActionFailed,
      );
      bloc.add(ActiveMembersInterestToggled(updated.profiles.single));
      final failed = await rejected as ActiveMembersActionFailed;
      expect(failed.profiles.single.interested, isTrue);
      expect(failed.failure.serverMessage, 'Not allowed.');
    },
  );
}
