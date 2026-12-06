import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/auth/domain/usecases/get_current_account.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/explore_members.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_member_interested.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

Map<String, Object?> page(int number, List<int> ids) => {
  'data': [
    for (final id in ids) {'id': id, 'name': 'Member $id'},
  ],
  'meta': {'current_page': number, 'last_page': 2, 'total': 3},
};

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;
  late ExploreBloc bloc;
  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
    profileRoutes(kit);
    final repository = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
    bloc = ExploreBloc(
      scope: ExploreScope.all,
      exploreMembers: ExploreMembers(repository),
      setInterested: SetMemberInterested(repository),
      getCurrentAccount: GetCurrentAccount(profile.auth),
      watchChanges: WatchDiscoveryChanges(repository),
    );
  });
  tearDown(() async {
    await bloc.close();
    await profile.dispose();
    await kit.dispose();
  });

  test(
    'pagination removes duplicate members and scope change reloads page one',
    () async {
      kit.adapter.on(
        'GET',
        '/home/explore',
        (request) => FakeResponse.json(
          200,
          request.uri.queryParameters['page'] == '2'
              ? page(2, [2, 3])
              : page(1, [1, 2]),
        ),
      );
      final initial = bloc.stream.firstWhere(
        (s) => s is ExploreLoaded && !s.loadingMore,
      );
      bloc.add(const ExploreStarted());
      await initial;
      final next = bloc.stream.firstWhere(
        (s) => s is ExploreLoaded && s.currentPage == 2,
      );
      bloc.add(const ExploreLoadMoreRequested());
      final paged = await next as ExploreLoaded;
      expect(paged.items.map((m) => m.id), [1, 2, 3]);
      final online = bloc.stream.firstWhere(
        (s) =>
            s is ExploreLoaded &&
            s.scope == ExploreScope.online &&
            !s.refreshing,
      );
      bloc.add(const ExploreScopeChanged(ExploreScope.online));
      await online;
      expect(
        kit.adapter
            .sent('GET', '/home/explore')
            .last
            .uri
            .queryParameters['online_only'],
        '1',
      );
      expect(
        kit.adapter
            .sent('GET', '/home/explore')
            .last
            .uri
            .queryParameters['page'],
        '1',
      );
    },
  );

  test(
    'withdrawing clears both flags and interest sets the role flag',
    () async {
      kit.adapter
        ..reply('GET', '/home/explore', 200, {
          'data': [
            {'id': 1, 'name': 'Arjun', 'role': 'boy', 'liked': true},
          ],
          'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
        })
        ..reply('PUT', '/home/interactions/1', 200, {'active': true});
      final initial = bloc.stream.firstWhere(
        (s) => s is ExploreLoaded && !s.loadingMore,
      );
      bloc.add(const ExploreStarted());
      final loaded = await initial as ExploreLoaded;
      expect(loaded.items.single.liked, isTrue);
      final withdrawn = bloc.stream.firstWhere(
        (s) => s is ExploreLoaded && s.pending.isEmpty && s != loaded,
      );
      bloc.add(ExploreInterestToggled(loaded.items.single));
      final after = await withdrawn as ExploreLoaded;
      expect(after.items.single.liked, isFalse);
      expect(after.items.single.interestSent, isFalse);
      // The next tap sends interest again, not another withdrawal.
      final again = bloc.stream.firstWhere(
        (s) => s is ExploreLoaded && s.items.single.interestSent == true,
      );
      bloc.add(ExploreInterestToggled(after.items.single));
      final sent = await again as ExploreLoaded;
      expect(sent.items.single.interestSent, isTrue);
      expect(sent.items.single.liked, isFalse);
      expect(
        [
          for (final r in kit.adapter.sent('PUT', '/home/interactions/1'))
            '${r.json['type']}:${r.json['active']}',
        ],
        ['like:false', 'interest:true'],
      );
    },
  );

  test('failed first load can be retried', () async {
    kit.adapter.reply('GET', '/home/explore', 403, {
      'message': 'Profile incomplete.',
    });
    final failed = bloc.stream.firstWhere((s) => s is ExploreFailure);
    bloc.add(const ExploreStarted());
    expect(
      (await failed as ExploreFailure).failure.serverMessage,
      'Profile incomplete.',
    );
    kit.adapter.reply('GET', '/home/explore', 200, page(1, [1]));
    final retried = bloc.stream.firstWhere((s) => s is ExploreLoaded);
    bloc.add(const ExploreRetried());
    expect((await retried as ExploreLoaded).items.single.id, 1);
  });
}
