import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/data/datasources/discovery_remote_data_source.dart';
import 'package:luvzy_app/modules/discovery/data/repositories/discovery_repository_impl.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/explore_members.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/set_member_interested.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_discovery_changes.dart';
import 'package:luvzy_app/modules/discovery/domain/usecases/watch_member_presence.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

Map<String, Object?> page(int number, List<int> ids) => {
  'data': [
    for (final id in ids) {'id': id, 'name': 'Member $id'},
  ],
  'meta': {'current_page': number, 'last_page': 2, 'total': 3},
};

void main() {
  pagingTests();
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
      watchChanges: WatchDiscoveryChanges(repository),
      watchPresence: WatchMemberPresence(repository),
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
        (s) => s is ExploreLoaded && s.items.length == 3,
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

/// Serves `/home/explore` out of [ids] (a live list the test may edit), by the
/// page and page size the app asks for.
FakeResponse _serve(RecordedRequest request, List<int> ids) {
  final query = request.uri.queryParameters;
  final number = int.parse(query['page'] ?? '1');
  final size = int.parse(query['per_page'] ?? '24');
  final last = ids.isEmpty ? 1 : (ids.length / size).ceil();
  return FakeResponse.json(
    200,
    pageJson(
      [
        for (final id in ids.skip((number - 1) * size).take(size))
          memberJson(id, 'Member $id'),
      ],
      page: number,
      last: last,
      total: ids.length,
    ),
  );
}

void pagingTests() {
  for (final role in const ['boy', 'girl']) {
    group('ExploreBloc paging ($role viewer)', () {
      late ModuleTestKit kit;
      late DiscoveryKit discovery;
      late ExploreBloc bloc;

      setUp(() {
        kit = ModuleTestKit();
        discovery = DiscoveryKit(kit, role: role);
        bloc = discovery.exploreBloc();
      });
      tearDown(() async {
        await bloc.close();
        await discovery.dispose();
        await kit.dispose();
      });

      Iterable<RecordedRequest> sent() =>
          kit.adapter.sent('GET', '/home/explore');

      Future<ExploreLoaded> loaded([
        bool Function(ExploreLoaded s)? where,
      ]) async =>
          await bloc.stream.firstWhere(
                (s) =>
                    s is ExploreLoaded &&
                    s is! ExploreActionFailed &&
                    (where?.call(s) ?? true),
              )
              as ExploreLoaded;

      Future<ExploreLoaded> start(List<int> ids) async {
        kit.adapter.on('GET', '/home/explore', (r) => _serve(r, ids));
        final first = loaded((s) => !s.loadingMore && !s.refreshing);
        bloc.add(const ExploreStarted());
        return first;
      }

      test('asks for 24 a page and appends without duplicates', () async {
        final ids = [for (var i = 1; i <= 240; i++) i];
        var state = await start(ids);
        expect(sent().single.uri.queryParameters['per_page'], '24');
        expect(state.items, hasLength(24));
        for (var page = 2; page <= 10; page++) {
          final next = loaded((s) => s.items.length == page * 24);
          bloc.add(const ExploreLoadMoreRequested());
          state = await next;
        }
        expect(state.items.map((m) => m.id), ids);
        expect(state.hasMore, isFalse);
        expect(sent(), hasLength(10));
        // The end of the list sends nothing more.
        bloc.add(const ExploreLoadMoreRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sent(), hasLength(10));
      });

      test('rapid requests send one request while one is in flight', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        final gate = Completer<void>();
        var pageTwoCalls = 0;
        kit.adapter.on('GET', '/home/explore', (r) async {
          if (r.uri.queryParameters['page'] == '2') {
            pageTwoCalls++;
            await gate.future;
          }
          return _serve(r, ids);
        });
        final first = loaded((s) => !s.loadingMore);
        bloc.add(const ExploreStarted());
        await first;
        for (var i = 0; i < 6; i++) {
          bloc.add(const ExploreLoadMoreRequested());
        }
        final busy = await loaded((s) => s.loadingMore);
        expect(busy.canLoadMore, isFalse);
        gate.complete();
        final done = await loaded((s) => s.items.length == 48);
        expect(done.items.map((m) => m.id), [for (var i = 1; i <= 48; i++) i]);
        expect(pageTwoCalls, 1);
      });

      test('a failed page pauses auto-load until Try again', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        var failing = true;
        kit.adapter.on('GET', '/home/explore', (r) {
          if (failing && r.uri.queryParameters['page'] == '2') {
            return FakeResponse.json(500, {'message': 'Boom.'});
          }
          return _serve(r, ids);
        });
        final first = loaded((s) => !s.loadingMore);
        bloc.add(const ExploreStarted());
        await first;
        bloc.add(const ExploreLoadMoreRequested());
        final failed = await loaded((s) => s.loadMoreFailure != null);
        expect(failed.items, hasLength(24));
        expect(failed.canLoadMore, isFalse);
        // Scrolling again does not ask while the failure shows.
        bloc.add(const ExploreLoadMoreRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sent(), hasLength(2));
        failing = false;
        bloc.add(const ExploreLoadMoreRetried());
        final done = await loaded(
          (s) => s.items.length == 48 && s.loadMoreFailure == null,
        );
        expect(done.items.map((m) => m.id), [for (var i = 1; i <= 48; i++) i]);
      });

      test('realtime merges page one and keeps the loaded rows', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        await start(ids);
        bloc.add(const ExploreLoadMoreRequested());
        await loaded((s) => s.items.length == 48);
        ids.insert(0, 1000);
        kit.pushUpdate(['explore']);
        final state = await loaded((s) => s.items.first.id == 1000);
        expect(state.items.map((m) => m.id), [
          1000,
          for (var i = 1; i <= 48; i++) i,
        ]);
        expect(state.total, 61);
      });

      test('a failed realtime merge is silent', () async {
        var calls = 0;
        kit.adapter.on('GET', '/home/explore', (r) {
          calls++;
          return calls == 1
              ? _serve(r, [1, 2, 3])
              : FakeResponse.json(500, {'message': 'Boom.'});
        });
        final first = loaded((s) => !s.loadingMore);
        bloc.add(const ExploreStarted());
        await first;
        kit.pushUpdate(['explore']);
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(calls, 2);
        final state = bloc.state as ExploreLoaded;
        expect(state.items, hasLength(3));
        expect(state.loadMoreFailure, isNull);
      });

      test('a filter change drops the stale next page', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        final gate = Completer<void>();
        kit.adapter.on('GET', '/home/explore', (r) async {
          final q = r.uri.queryParameters;
          if (q['page'] == '2' && q['q'] == null) await gate.future;
          return _serve(r, q['q'] == null ? ids : [901, 902]);
        });
        final first = loaded((s) => !s.loadingMore);
        bloc.add(const ExploreStarted());
        await first;
        bloc.add(const ExploreLoadMoreRequested());
        await loaded((s) => s.loadingMore);
        bloc.add(const ExploreFiltersChanged(ExploreFilters(query: 'x')));
        final searched = await loaded(
          (s) => !s.refreshing && s.items.length == 2,
        );
        expect(searched.items.map((m) => m.id), [901, 902]);
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final now = bloc.state as ExploreLoaded;
        expect(now.items.map((m) => m.id), [901, 902]);
        expect(now.loadingMore, isFalse);
      });

      test('clearing with nothing to clear sends no request', () async {
        await start([1, 2, 3]);
        bloc.add(const ExploreFiltersCleared());
        await Future<void>.delayed(const Duration(milliseconds: 30));
        expect(sent(), hasLength(1));
      });

      test('clearing while Online is on leaves it in one request and keeps '
          'the sort', () async {
        await start([1, 2, 3]);
        bloc.add(
          const ExploreFiltersChanged(ExploreFilters(sort: ExploreSort.recent)),
        );
        await loaded(
          (s) => !s.refreshing && s.filters.sort == ExploreSort.recent,
        );
        bloc.add(const ExploreScopeChanged(ExploreScope.online));
        await loaded((s) => !s.refreshing && s.scope == ExploreScope.online);
        final before = sent().length;

        bloc.add(const ExploreFiltersCleared());
        final cleared = await loaded(
          (s) => !s.refreshing && s.scope == ExploreScope.all,
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));

        expect(sent(), hasLength(before + 1));
        final query = sent().last.uri.queryParameters;
        expect(query.containsKey('online_only'), isFalse);
        expect(query['sort'], 'recent');
        expect(cleared.filters, const ExploreFilters(sort: ExploreSort.recent));
      });

      for (final next in const ['scope', 'filters']) {
        test(
          'a clear followed by a $next change keeps the last result',
          () async {
            final gate = Completer<void>();
            var gated = false;
            kit.adapter.on('GET', '/home/explore', (r) async {
              final q = r.uri.queryParameters;
              final plain = q['q'] == null && q['online_only'] == null;
              if (gated && plain) await gate.future;
              if (q['online_only'] != null || q['q'] == 'y') {
                return _serve(r, [7, 8]);
              }
              return _serve(r, [1, 2, 3]);
            });
            final first = loaded((s) => !s.loadingMore && !s.refreshing);
            bloc.add(const ExploreStarted());
            await first;
            bloc.add(const ExploreFiltersChanged(ExploreFilters(query: 'x')));
            await loaded((s) => !s.refreshing && s.filters.query == 'x');
            gated = true;

            bloc.add(const ExploreFiltersCleared());
            bloc.add(
              next == 'scope'
                  ? const ExploreScopeChanged(ExploreScope.online)
                  : const ExploreFiltersChanged(ExploreFilters(query: 'y')),
            );
            final last = await loaded(
              (s) => !s.refreshing && s.items.length == 2,
            );
            expect(last.items.map((m) => m.id), [7, 8]);
            gate.complete();
            await Future<void>.delayed(const Duration(milliseconds: 30));
            final now = bloc.state as ExploreLoaded;
            expect(now.items.map((m) => m.id), [7, 8]);
            expect(now.refreshing, isFalse);
          },
        );
      }

      test('a clear drops the stale next page', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        final gate = Completer<void>();
        kit.adapter.on('GET', '/home/explore', (r) async {
          final q = r.uri.queryParameters;
          if (q['page'] == '2' && q['city'] == 'Kochi') await gate.future;
          return _serve(r, ids);
        });
        final first = loaded((s) => !s.loadingMore && !s.refreshing);
        bloc.add(const ExploreStarted());
        await first;
        bloc.add(const ExploreFiltersChanged(ExploreFilters(city: 'Kochi')));
        await loaded((s) => !s.refreshing && s.filters.city == 'Kochi');
        bloc.add(const ExploreLoadMoreRequested());
        await loaded((s) => s.loadingMore);

        bloc.add(const ExploreFiltersCleared());
        final cleared = await loaded(
          (s) => !s.refreshing && s.filters.city == ExploreFilters.none,
        );
        expect(cleared.loadingMore, isFalse);
        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 30));
        final now = bloc.state as ExploreLoaded;
        expect(now.items.map((m) => m.id), ids.take(24));
        expect(now.loadingMore, isFalse);
      });

      test('withdrawing keeps the next page aligned', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        final state = await start(ids);
        kit.adapter.reply('PUT', '/home/interactions/1', 200, {'ok': true});
        // The server drops the row too.
        ids.remove(1);
        bloc.add(ExploreInterestWithdrawn(state.items.first));
        await loaded((s) => s.items.length == 23);
        // Page one again (the rows shifted up), then page two: no row skipped.
        bloc.add(const ExploreLoadMoreRequested());
        await loaded((s) => s.items.length == 24 && !s.loadingMore);
        bloc.add(const ExploreLoadMoreRequested());
        final done = await loaded((s) => s.items.length == 48);
        expect(done.items.map((m) => m.id), [for (var i = 2; i <= 49; i++) i]);
        expect(done.total, 59);
      });
    });
  }
}
