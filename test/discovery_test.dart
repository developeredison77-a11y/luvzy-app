import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/data/call_models.dart';
import 'package:luvzy_app/features/calls/data/call_permissions.dart';
import 'package:luvzy_app/features/calls/data/rtc_engine_gateway.dart';
import 'package:luvzy_app/features/calls/presentation/state/call_controller.dart';
import 'package:luvzy_app/features/discovery/data/discovery_models.dart';
import 'package:luvzy_app/features/discovery/data/discovery_repository.dart';
import 'package:luvzy_app/features/discovery/presentation/screens/discovery_screens.dart';
import 'package:luvzy_app/features/discovery/presentation/state/discovery_providers.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _page(
  List<Map<String, Object?>> items, {
  int page = 1,
  int last = 1,
  int total = 0,
}) => {
  'data': items,
  'meta': {
    'current_page': page,
    'last_page': last,
    'total': total == 0 ? items.length : total,
  },
  'filters': {
    'cities': ['Kochi', 'Pune'],
    'interests': ['Music', 'Travel'],
  },
};

void main() {
  group('DiscoveryRepository', () {
    test('explore sends filters, pagination and repeated actions[]', () async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 200, _page([member(7, 'Mira')]));
      final repository = DiscoveryRepository(testApi(transport));
      final page = await repository.explore(
        const ExploreFilters(
          query: ' Mira ',
          city: 'Pune',
          interest: 'Music',
          ageRange: '25-29',
          actions: ['video', 'chat'],
        ),
        page: 2,
        perPage: 8,
        favoritesOnly: true,
      );
      final uri = transport.requests.single.uri;
      expect(uri.queryParametersAll['q'], ['Mira']);
      expect(uri.queryParametersAll['city'], ['Pune']);
      expect(uri.queryParametersAll['interest'], ['Music']);
      expect(uri.queryParametersAll['age_range'], ['25-29']);
      expect(uri.queryParametersAll['actions[]'], ['video', 'chat']);
      expect(uri.queryParametersAll['page'], ['2']);
      expect(uri.queryParametersAll['per_page'], ['8']);
      expect(uri.queryParametersAll['favorites_only'], ['1']);
      expect(page.items.single.name, 'Mira');
      expect(page.items.single.videoRate, 40);
      expect(page.cities, ['Kochi', 'Pune']);
    });

    test('default filters add nothing but page and per_page', () async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 200, _page([]));
      await DiscoveryRepository(
        testApi(transport),
      ).explore(const ExploreFilters());
      expect(transport.requests.single.uri.queryParameters.keys.toSet(), {
        'page',
        'per_page',
      });
    });

    test('interaction and profile-key endpoints use PUT with active', () async {
      final transport = FakeTransport()
        ..reply('PUT', '/home/interactions/7', 200, {'active': true})
        ..reply('PUT', '/home/active-profiles/abc_-xyz/interest', 200, {
          'active': false,
        });
      final repository = DiscoveryRepository(testApi(transport));
      await repository.setInteraction(7, InteractionType.block, true);
      await repository.setActiveProfileInterest('abc_-xyz', false);
      expect(
        transport.bodyOf(transport.sent('PUT', '/home/interactions/7').single),
        {'type': 'block', 'active': true},
      );
      expect(
        transport.bodyOf(
          transport
              .sent('PUT', '/home/active-profiles/abc_-xyz/interest')
              .single,
        ),
        {'active': false},
      );
    });

    test('active profiles parse rates and keep the opaque key', () async {
      final transport = FakeTransport()
        ..reply('GET', '/home/active-profiles', 200, {
          'data': [
            {
              'profile_key': 'k1',
              'name': 'Isha',
              'age': 24,
              'photo': 'http://localhost/api/v1/home/active-profiles/k1/photo',
              'liked': true,
              'interested': false,
              'video_call_enabled': true,
              'audio_call_enabled': false,
              'coins_per_minute_video': 30,
              'coins_per_minute_audio': null,
            },
          ],
          'online_count': 5,
        });
      final result = await DiscoveryRepository(
        testApi(transport),
      ).activeProfiles();
      expect(result.online, 5);
      final profile = result.profiles.single;
      expect(profile.profileKey, 'k1');
      expect(profile.id, isNull);
      expect(profile.videoEnabled, isTrue);
      expect(profile.videoRate, 30);
      expect(profile.photo, startsWith('https://api.test/api/v1/home/'));
    });
  });

  group('ExploreController', () {
    test('loads, paginates without duplicates and flags a 403', () async {
      final transport = FakeTransport()
        ..on('GET', '/home/explore', (request) {
          final page = request.uri.queryParameters['page'];
          return page == '2'
              ? jsonResponse(
                  200,
                  _page(
                    [member(2, 'Two'), member(3, 'Three')],
                    page: 2,
                    last: 2,
                    total: 3,
                  ),
                )
              : jsonResponse(
                  200,
                  _page(
                    [member(1, 'One'), member(2, 'Two')],
                    last: 2,
                    total: 3,
                  ),
                );
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      const scope = ExploreScope.explore;
      final sub = container.listen(
        exploreControllerProvider(scope),
        (_, __) {},
      );
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      var state = container.read(exploreControllerProvider(scope));
      expect(state.items.map((p) => p.id), [1, 2]);
      expect(state.hasMore, isTrue);
      await container
          .read(exploreControllerProvider(scope).notifier)
          .loadMore();
      state = container.read(exploreControllerProvider(scope));
      expect(state.items.map((p) => p.id), [1, 2, 3]);
      expect(state.hasMore, isFalse);
      expect(state.total, 3);
      sub.close();
    });

    test(
      'filters reset the list and 403 marks the profile incomplete',
      () async {
        final transport = FakeTransport()
          ..on('GET', '/home/explore', (request) {
            if (request.uri.queryParameters['city'] == 'Kochi') {
              return jsonResponse(403, {'message': 'Nope.'});
            }
            return jsonResponse(200, _page([member(1, 'One')]));
          });
        final container = testContainer(transport);
        addTearDown(container.dispose);
        const scope = ExploreScope.explore;
        final sub = container.listen(
          exploreControllerProvider(scope),
          (_, __) {},
        );
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        await container
            .read(exploreControllerProvider(scope).notifier)
            .setFilters(const ExploreFilters(city: 'Kochi'));
        final state = container.read(exploreControllerProvider(scope));
        expect(state.profileIncomplete, isTrue);
        expect(state.items, isEmpty);
        sub.close();
      },
    );
  });

  group('InteractionsController', () {
    test('applies the change and reverts when the server refuses', () async {
      final transport = FakeTransport()
        ..reply('PUT', '/home/interactions/7', 404, {
          'message': 'That could not be found.',
        });
      final container = testContainer(transport);
      addTearDown(container.dispose);
      final controller = container.read(interactionsProvider.notifier);
      final error = await controller.set(7, InteractionType.like, true);
      expect(error, 'That could not be found.');
      expect(container.read(interactionsProvider)[7]?.liked, isNull);

      transport.reply('PUT', '/home/interactions/7', 200, {'active': true});
      expect(await controller.set(7, InteractionType.like, true), isNull);
      expect(container.read(interactionsProvider)[7]?.liked, isTrue);
    });
  });

  group('screens', () {
    testWidgets('explore renders server profiles and filters', (tester) async {
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/home/explore',
          200,
          _page([
            member(1, 'Mira'),
            member(2, 'Isha', city: 'Kochi'),
          ], total: 12),
        );
      await pumpScreen(tester, const ExploreScreen(), transport);
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text('Isha, 26'), findsOneWidget);
      expect(find.text('Available profiles · 12'), findsOneWidget);
      expect(find.text('Music · Travel'), findsNWidgets(2));

      await tester.enterText(find.byType(TextField), 'mir');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(
        transport
            .sent('GET', '/home/explore')
            .any((r) => r.uri.queryParameters['q'] == 'mir'),
        isTrue,
      );
    });

    testWidgets('explore shows the error state with retry', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 500, {'message': 'Server broke.'});
      await pumpScreen(tester, const ExploreScreen(), transport);
      expect(find.text('Profiles unavailable'), findsOneWidget);
      expect(find.text('Server broke.'), findsOneWidget);
      transport.reply('GET', '/home/explore', 200, _page([member(1, 'Mira')]));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Mira, 26'), findsOneWidget);
    });

    testWidgets('explore asks to complete the profile on 403', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 403, {'message': 'x'});
      await pumpScreen(tester, const ExploreScreen(), transport);
      expect(find.text('Complete your profile'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
    });

    testWidgets('discover shows the deck and sends a like', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 200, _page([member(1, 'Mira')]))
        ..reply('GET', '/home/profiles/1', 200, {
          'data': member(1, 'Mira'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('PUT', '/home/interactions/1', 200, {'active': true});
      await pumpScreen(tester, const DiscoverScreen(), transport);
      expect(find.text('Mira, 26'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pumpAndSettle();
      expect(
        transport.bodyOf(transport.sent('PUT', '/home/interactions/1').single),
        {'type': 'like', 'active': true},
      );
      expect(find.text('Mira saved to Likes.'), findsOneWidget);
    });

    testWidgets('profile detail shows server data and call buttons', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/1', 200, {
          'data': {
            ...member(1, 'Mira'),
            'available_actions': null,
            'video_coins_per_minute': null,
          },
          'liked': true,
          'interest_sent': false,
        });
      await pumpScreen(
        tester,
        ProfileDetailScreen(
          personId: 1,
          seed: MemberProfile.fromJson(member(1, 'Mira', actions: ['video'])),
        ),
        transport,
      );
      expect(find.text('Mira, 26'), findsOneWidget);
      expect(find.text('Mira loves long walks.'), findsOneWidget);
      expect(find.text('Liked'), findsOneWidget);
      expect(find.text('Video intro'), findsOneWidget);
      // The seed says video only, so there is no audio or chat button.
      expect(find.text('Audio call'), findsNothing);
      expect(find.text('Message'), findsNothing);
      expect(find.text('VERIFIED PROFILE'), findsOneWidget);
      expect(find.text('FICTIONAL DEMO PROFILE'), findsNothing);
    });

    testWidgets('the video button starts a real call to that member', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/1', 200, {
          'data': member(1, 'Mira'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('GET', '/wallet', 200, {
          'data': {
            'balance': 600,
            'payments': {'enabled': true},
          },
        })
        ..reply('POST', '/calls', 201, {
          'data': {
            'call': {
              'id': 5,
              'type': 'video',
              'status': 'ringing',
              'direction': 'outgoing',
              'peer': {'id': 1, 'name': 'Mira', 'age': 26},
              'rate_coins_per_minute': 40,
              'is_billable': true,
              'ring_expires_at': '2999-01-01T00:00:00+00:00',
            },
            'rtc': {
              'app_id': 'agora-app',
              'channel': 'lvz_5',
              'uid': 12,
              'token': 'tok',
              'expires_at': '2999-01-01T00:00:00+00:00',
            },
          },
        });
      final container = await pumpScreen(
        tester,
        ProfileDetailScreen(
          personId: 1,
          seed: MemberProfile.fromJson(member(1, 'Mira')),
        ),
        transport,
        overrides: [
          callConfigProvider.overrideWith(
            (ref) async => const CallConfig(enabled: true, appId: 'agora-app'),
          ),
          rtcEngineFactoryProvider.overrideWithValue(() => FakeRtc()),
          callPermissionsProvider.overrideWithValue(FakePermissions()),
        ],
        otherRoutes: {'/call/live': const Text('live call screen')},
      );
      // The old "sample profile cannot receive calls" notice is gone.
      await tester.ensureVisible(find.text('Video intro'));
      await tester.tap(find.text('Video intro'));
      await tester.pumpAndSettle();
      expect(find.text('Sample profile'), findsNothing);
      expect(find.text('Call Mira?'), findsOneWidget);
      expect(
        find.textContaining('First minute: 40 coins · Available: 600 coins'),
        findsOneWidget,
      );
      await tester.tap(find.text('Start call'));
      await tester.pumpAndSettle();
      final body = transport.bodyOf(transport.sent('POST', '/calls').single);
      expect(body['type'], 'video');
      expect(body['callee_id'], 1);
      expect(body.containsKey('profile_key'), isFalse);
      expect(find.text('live call screen'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    });

    testWidgets('profile detail shows an error when the profile is gone', (
      tester,
    ) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/profiles/9', 404, {
          'message': 'That could not be found.',
        });
      await pumpScreen(
        tester,
        const ProfileDetailScreen(personId: 9),
        transport,
      );
      expect(find.text('Profile unavailable'), findsOneWidget);
      expect(find.text('That could not be found.'), findsOneWidget);
    });

    testWidgets('likes list comes from explore favorites_only', (tester) async {
      final transport = FakeTransport()
        ..reply('GET', '/home/explore', 200, _page([member(4, 'Sara')]));
      await pumpScreen(tester, const LikesScreen(), transport);
      expect(find.text('Sara, 26'), findsOneWidget);
      expect(
        transport.requests.single.uri.queryParameters['favorites_only'],
        '1',
      );
    });

    testWidgets('girls send interest from the discover deck', (tester) async {
      final transport = FakeTransport()
        ..reply(
          'GET',
          '/home/explore',
          200,
          _page([
            {...member(1, 'Arun'), 'role': 'boy'},
          ]),
        )
        ..reply('GET', '/home/profiles/1', 200, {
          'data': member(1, 'Arun'),
          'liked': false,
          'interest_sent': false,
        })
        ..reply('PUT', '/home/interactions/1', 200, {'active': true});
      await pumpScreen(
        tester,
        const DiscoverScreen(),
        transport,
        profileType: 'girl',
      );
      await tester.tap(find.byIcon(Icons.favorite_border));
      await tester.pumpAndSettle();
      expect(
        transport.bodyOf(transport.sent('PUT', '/home/interactions/1').single),
        {'type': 'interest', 'active': true},
      );
      expect(find.text('Undo'), findsOneWidget);
    });
  });

  test('CustomerApiException from the repository keeps the server message', () {
    final transport = FakeTransport()
      ..reply('GET', '/home/explore', 422, {'message': 'Bad filter.'});
    expect(
      DiscoveryRepository(testApi(transport)).explore(const ExploreFilters()),
      throwsA(
        isA<CustomerApiException>().having(
          (e) => e.message,
          'm',
          'Bad filter.',
        ),
      ),
    );
  });
}
