// Edge cases for Explore and Online now paging at the bloc level, for boy and
// girl viewers: empty results, slow network, large lists, a query change
// mid-load, failure then retry, and realtime head merges during paging.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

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
          memberJson(id, 'Member $id', online: true),
      ],
      page: number,
      last: last,
      total: ids.length,
    ),
  );
}

void main() {
  for (final role in const ['boy', 'girl']) {
    for (final scope in const [ExploreScope.all, ExploreScope.onlineNow]) {
      group('paging edges ($role viewer, ${scope.name})', () {
        late ModuleTestKit kit;
        late DiscoveryKit discovery;
        late ExploreBloc bloc;

        setUp(() {
          kit = ModuleTestKit();
          discovery = DiscoveryKit(kit, role: role);
          bloc = discovery.exploreBloc(scope);
        });
        tearDown(() async {
          await bloc.close();
          await discovery.dispose();
          await kit.dispose();
        });

        Iterable<RecordedRequest> sent() =>
            kit.adapter.sent('GET', '/home/explore');
        int pageCalls(String page) =>
            sent().where((r) => r.uri.queryParameters['page'] == page).length;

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

        Future<ExploreLoaded> start() {
          final first = loaded((s) => !s.loadingMore && !s.refreshing);
          bloc.add(const ExploreStarted());
          return first;
        }

        test('empty first page shows no rows and asks for no page 2', () async {
          kit.adapter.on('GET', '/home/explore', (r) => _serve(r, []));
          final state = await start();
          expect(state.items, isEmpty);
          expect(state.hasMore, isFalse);
          bloc.add(const ExploreLoadMoreRequested());
          bloc.add(const ExploreLoadMoreRequested());
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(sent(), hasLength(1));
          expect((bloc.state as ExploreLoaded).items, isEmpty);
        });

        test('240 members arrive in 10 requests with no duplicates', () async {
          final ids = [for (var i = 1; i <= 240; i++) i];
          kit.adapter.on('GET', '/home/explore', (r) => _serve(r, ids));
          var state = await start();
          for (var page = 2; page <= 10; page++) {
            final next = loaded((s) => s.items.length == page * 24);
            bloc.add(const ExploreLoadMoreRequested());
            state = await next;
          }
          final got = state.items.map((m) => m.id).toList();
          expect(got, ids);
          expect(got.toSet(), hasLength(240));
          expect(state.hasMore, isFalse);
          expect(sent(), hasLength(10));
          bloc.add(const ExploreLoadMoreRequested());
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(sent(), hasLength(10));
          if (scope == ExploreScope.onlineNow) {
            expect(
              sent().every((r) => r.uri.queryParameters['online_only'] == '1'),
              isTrue,
            );
          }
        });

        test('slow page 2 with rapid scrolling sends one request', () async {
          final ids = [for (var i = 1; i <= 60; i++) i];
          final gate = Completer<void>();
          kit.adapter.on('GET', '/home/explore', (r) async {
            if (r.uri.queryParameters['page'] == '2') await gate.future;
            return _serve(r, ids);
          });
          await start();
          for (var i = 0; i < 20; i++) {
            bloc.add(const ExploreLoadMoreRequested());
            await Future<void>.delayed(const Duration(milliseconds: 1));
          }
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(pageCalls('2'), 1);
          expect((bloc.state as ExploreLoaded).loadingMore, isTrue);
          expect((bloc.state as ExploreLoaded).items, hasLength(24));
          gate.complete();
          final done = await loaded((s) => s.items.length == 48);
          expect(done.items.map((m) => m.id), [
            for (var i = 1; i <= 48; i++) i,
          ]);
          expect(pageCalls('2'), 1);
        });

        test('a failed page then Try again appends once', () async {
          final ids = [for (var i = 1; i <= 60; i++) i];
          var failing = true;
          kit.adapter.on('GET', '/home/explore', (r) {
            if (failing && r.uri.queryParameters['page'] == '2') {
              return FakeResponse.json(500, {'message': 'Boom.'});
            }
            return _serve(r, ids);
          });
          await start();
          bloc.add(const ExploreLoadMoreRequested());
          final failed = await loaded((s) => s.loadMoreFailure != null);
          expect(failed.items, hasLength(24));
          failing = false;
          bloc.add(const ExploreLoadMoreRetried());
          final done = await loaded(
            (s) => s.items.length == 48 && s.loadMoreFailure == null,
          );
          expect(done.items.map((m) => m.id), [
            for (var i = 1; i <= 48; i++) i,
          ]);
          expect(pageCalls('2'), 2);
        });

        test('a search change mid-load drops the stale page', () async {
          final ids = [for (var i = 1; i <= 60; i++) i];
          final gate = Completer<void>();
          kit.adapter.on('GET', '/home/explore', (r) async {
            final q = r.uri.queryParameters;
            if (q['page'] == '2' && q['q'] == null) await gate.future;
            return _serve(r, q['q'] == null ? ids : [901, 902]);
          });
          await start();
          bloc.add(const ExploreLoadMoreRequested());
          await loaded((s) => s.loadingMore);
          bloc.add(const ExploreFiltersChanged(ExploreFilters(query: 'x')));
          await loaded((s) => !s.refreshing && s.items.length == 2);
          gate.complete();
          await Future<void>.delayed(const Duration(milliseconds: 40));
          final now = bloc.state as ExploreLoaded;
          expect(now.items.map((m) => m.id), [901, 902]);
          expect(now.loadingMore, isFalse);
          expect(now.hasMore, isFalse);
        });

        test('a head refresh during page 2 starts no second page 2', () async {
          final ids = [for (var i = 1; i <= 60; i++) i];
          final gate = Completer<void>();
          kit.adapter.on('GET', '/home/explore', (r) async {
            if (r.uri.queryParameters['page'] == '2') await gate.future;
            return _serve(r, ids);
          });
          await start();
          bloc.add(const ExploreLoadMoreRequested());
          await loaded((s) => s.loadingMore);
          ids.insert(0, 1000);
          kit.pushUpdate(['explore']);
          await Future<void>.delayed(const Duration(milliseconds: 80));
          bloc.add(const ExploreLoadMoreRequested());
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(pageCalls('2'), 1);
          gate.complete();
          final done = await loaded(
            (s) => !s.loadingMore && s.items.length > 24,
          );
          final got = done.items.map((m) => m.id).toList();
          expect(got.toSet(), hasLength(got.length));
          expect(got.first, 1000);
          expect(pageCalls('2'), 1);
        });

        test('a realtime head merge that drops rows is refilled by the next '
            'page without gaps or duplicates', () async {
          final ids = [for (var i = 1; i <= 120; i++) i];
          kit.adapter.on('GET', '/home/explore', (r) => _serve(r, ids));
          await start();
          bloc.add(const ExploreLoadMoreRequested());
          await loaded((s) => s.items.length == 48);
          bloc.add(const ExploreLoadMoreRequested());
          await loaded((s) => s.items.length == 72);
          ids.removeWhere((i) => i == 3 || i == 4 || i == 5);
          kit.pushUpdate(['explore']);
          final merged = await loaded(
            (s) => !s.items.any((m) => m.id == 3) && !s.refreshing,
          );
          expect(
            merged.items.map((m) => m.id).toSet(),
            hasLength(merged.items.length),
          );
          expect(merged.items.length, lessThan(72));
          bloc.add(const ExploreLoadMoreRequested());
          final filled = await loaded(
            (s) => !s.loadingMore && s.items.length > merged.items.length,
          );
          final got = filled.items.map((m) => m.id).toList();
          expect(got.toSet(), hasLength(got.length));
          // Every row is the server's, in server order, with none skipped.
          expect(got, ids.take(got.length).toList());
        });
      });
    }
  }
}
