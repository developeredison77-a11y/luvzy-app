import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/interaction.dart';

import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late DiscoveryRepositoryImpl repository;
  setUp(() {
    kit = ModuleTestKit();
    repository = DiscoveryRepositoryImpl(
      DiscoveryRemoteDataSource(kit.api),
      kit.hub,
    );
  });
  tearDown(() async => kit.dispose());

  test('explore sends scoped filters and maps pagination and media', () async {
    kit.adapter.reply('GET', '/home/explore', 200, {
      'data': [
        {
          'id': 7,
          'name': 'Mira',
          'photo': 'http://localhost/api/v1/home/profiles/7/photo',
          'video_coins_per_minute': 40,
        },
      ],
      'meta': {'current_page': 2, 'last_page': 3, 'total': 18},
      'filters': {
        'cities': ['Pune'],
        'interests': ['Music'],
      },
    });
    final page = await repository.explore(
      scope: ExploreScope.liked,
      filters: const ExploreFilters(
        query: ' Mira ',
        city: 'Pune',
        interest: 'Music',
        ageRange: '25-29',
        actions: ['video', 'chat'],
      ),
      page: 2,
    );
    final query = kit.adapter
        .sent('GET', '/home/explore')
        .single
        .uri
        .queryParametersAll;
    expect(query['q'], ['Mira']);
    expect(query['actions[]'], ['video', 'chat']);
    expect(query['favorites_only'], ['1']);
    expect(query['page'], ['2']);
    expect(query['per_page'], ['20']);
    expect(query['city'], ['Pune']);
    expect(query['interest'], ['Music']);
    expect(query['age_range'], ['25-29']);
    expect(page.hasMore, isTrue);
    expect(page.items.single.name, 'Mira');
    expect(page.items.single.videoRate, 40);
    expect(page.items.single.photoUrl, startsWith('https://api.test/api/v1/'));
    expect(page.cities, ['Pune']);
  });

  test('active profiles send a limit only when one is asked', () async {
    kit.adapter.reply('GET', '/home/active-profiles', 200, {
      'data': [],
      'online_count': 40,
    });
    await repository.activeProfiles();
    await repository.activeProfiles(limit: 20);
    final sent = kit.adapter.sent('GET', '/home/active-profiles').toList();
    expect(sent.first.uri.queryParameters.containsKey('limit'), isFalse);
    expect(sent.last.uri.queryParameters['limit'], '20');
  });

  test('online and mutual scopes send only their own scope', () async {
    kit.adapter.reply('GET', '/home/explore', 200, {'data': [], 'meta': {}});
    for (final scope in [ExploreScope.online, ExploreScope.mutual]) {
      await repository.explore(
        scope: scope,
        filters: const ExploreFilters(),
        page: 1,
      );
    }
    final requests = kit.adapter.sent('GET', '/home/explore').toList();
    expect(requests[0].uri.queryParameters['online_only'], '1');
    expect(requests[0].uri.queryParameters.containsKey('mutual_only'), isFalse);
    expect(requests[1].uri.queryParameters['mutual_only'], '1');
    expect(requests[1].uri.queryParameters.containsKey('online_only'), isFalse);
  });

  test('received likes and profile actions use server responses', () async {
    kit.adapter
      ..reply('GET', '/home/likes-received', 200, {
        'data': [
          {'id': 7, 'name': 'Mira', 'liked_you': true},
        ],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 1},
      })
      ..reply('GET', '/home/profiles/7', 200, {
        'data': {'id': 7, 'name': 'Mira'},
        'liked': true,
        'interest_sent': false,
      })
      ..reply('PUT', '/home/interactions/7', 200, {'active': true})
      ..reply('PUT', '/home/active-profiles/key123/interest', 200, {
        'active': false,
      })
      ..reply('PUT', '/home/active-profiles/key123/like', 200, {
        'active': true,
      });
    final likes = await repository.likesReceived(
      page: 1,
      perPage: 20,
      query: ' Mira ',
    );
    expect(likes.items.single.likedYou, isTrue);
    expect(
      kit.adapter
          .sent('GET', '/home/likes-received')
          .single
          .uri
          .queryParameters['q'],
      'Mira',
    );
    expect((await repository.memberDetail(7)).liked, isTrue);
    for (final type in InteractionType.values) {
      expect(await repository.setInteraction(7, type, true), isTrue);
      expect(kit.adapter.sent('PUT', '/home/interactions/7').last.json, {
        'type': type.name,
        'active': true,
      });
    }
    expect(await repository.setActiveProfileInterest('key123', false), isFalse);
    expect(await repository.setActiveProfileLike('key123', true), isTrue);
  });

  test('server authorization failure reaches caller', () async {
    kit.adapter.reply('GET', '/home/explore', 403, {
      'message': 'Profile incomplete.',
    });
    await expectLater(
      repository.explore(
        scope: ExploreScope.all,
        filters: const ExploreFilters(),
        page: 1,
      ),
      throwsA(
        isA<Failure>().having(
          (f) => f.serverMessage,
          'message',
          'Profile incomplete.',
        ),
      ),
    );
  });
}
