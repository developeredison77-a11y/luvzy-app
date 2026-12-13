import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_bloc.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

const _perPage = 24;

/// Serves one `/home/likes-received` page out of [ids] (a live list the test
/// may edit), [_perPage] rows a page.
FakeResponse _page(RecordedRequest request, List<int> ids) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final last = ids.isEmpty ? 1 : (ids.length / _perPage).ceil();
  final slice = ids.skip((page - 1) * _perPage).take(_perPage);
  return FakeResponse.json(
    200,
    pageJson(
      [for (final id in slice) likeJson(id, 'Member $id')],
      page: page,
      last: last,
      total: ids.length,
    ),
  );
}

/// Lets a pushed realtime update pass the hub's real-time debounce.
Future<void> _letRealtimeArrive() =>
    Future<void>.delayed(const Duration(milliseconds: 60));

/// Waits (real time) until [done] holds, for a request still on its way.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  for (final role in const ['boy', 'girl']) {
    group('LikesBloc ($role viewer)', () {
      late ModuleTestKit kit;
      late DiscoveryKit discovery;
      late LikesBloc bloc;

      setUp(() {
        kit = ModuleTestKit();
        discovery = DiscoveryKit(kit, role: role);
        bloc = discovery.likesBloc();
      });

      tearDown(() async {
        await bloc.close();
        await discovery.dispose();
        await kit.dispose();
      });

      Iterable<RecordedRequest> sent() =>
          kit.adapter.sent('GET', '/home/likes-received');

      Future<LikesLoaded> loaded([bool Function(LikesLoaded s)? where]) async {
        bool ok(LikesState s) => s is LikesLoaded && (where?.call(s) ?? true);
        final current = bloc.state;
        if (ok(current)) return current as LikesLoaded;
        return await bloc.stream.firstWhere(ok) as LikesLoaded;
      }

      test('loads 24 a page, appends, and stops at the end', () async {
        final ids = [for (var i = 1; i <= 30; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        bloc.add(const LikesStarted());
        var state = await loaded();
        expect(state.items, hasLength(24));
        expect(state.hasMore, isTrue);
        expect(state.total, 30);
        expect(sent().single.uri.queryParameters['per_page'], '24');

        bloc.add(const LikesLoadMoreRequested());
        state = await loaded((s) => s.items.length == 30);
        expect(state.hasMore, isFalse);
        expect(state.loadFailure, isNull);

        bloc.add(const LikesLoadMoreRequested());
        bloc.add(const LikesLoadMoreRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sent(), hasLength(2));
      });

      test('rapid load-more events send one request', () async {
        final ids = [for (var i = 1; i <= 100; i++) i];
        final gate = Completer<void>();
        kit.adapter.on('GET', '/home/likes-received', (r) async {
          if (r.uri.queryParameters['page'] == '2') await gate.future;
          return _page(r, ids);
        });
        bloc.add(const LikesStarted());
        await loaded();
        for (var i = 0; i < 6; i++) {
          bloc.add(const LikesLoadMoreRequested());
        }
        final busy = await loaded((s) => s.loadingMore);
        expect(busy.items, hasLength(24));
        await _until(
          () => sent().any((r) => r.uri.queryParameters['page'] == '2'),
        );
        expect(
          sent().where((r) => r.uri.queryParameters['page'] == '2'),
          hasLength(1),
        );
        gate.complete();
        final done = await loaded((s) => !s.loadingMore && s.items.length > 24);
        expect(done.items, hasLength(48));
      });

      test('a failed page pauses auto-load; Try again appends it', () async {
        final ids = [for (var i = 1; i <= 50; i++) i];
        var failPage2 = true;
        kit.adapter.on('GET', '/home/likes-received', (r) {
          if (r.uri.queryParameters['page'] == '2' && failPage2) {
            return FakeResponse.json(500, {'message': 'Boom.'});
          }
          return _page(r, ids);
        });
        bloc.add(const LikesStarted());
        await loaded();
        bloc.add(const LikesLoadMoreRequested());
        var state = await loaded((s) => s.loadFailure != null);
        expect(state.items, hasLength(24));
        expect(state.loadingMore, isFalse);

        // Scrolling does not retry while the failure shows.
        bloc.add(const LikesLoadMoreRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sent(), hasLength(2));

        failPage2 = false;
        bloc.add(const LikesLoadMoreRetried());
        state = await loaded((s) => s.items.length == 48);
        expect(state.loadFailure, isNull);
        expect(state.items.map((l) => l.profile.id).toSet(), hasLength(48));
      });

      test('a short first page needs no further request', () async {
        final ids = [1, 2, 3];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        bloc.add(const LikesStarted());
        final state = await loaded();
        expect(state.hasMore, isFalse);
        bloc.add(const LikesLoadMoreRequested());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(sent(), hasLength(1));
      });

      test('a new search restarts and drops the stale page', () async {
        final ids = [for (var i = 1; i <= 100; i++) i];
        final gate = Completer<void>();
        kit.adapter.on('GET', '/home/likes-received', (r) async {
          final q = r.uri.queryParameters['q'];
          if (q == null && r.uri.queryParameters['page'] == '2') {
            await gate.future;
          }
          if (q == 'Asha') {
            return FakeResponse.json(
              200,
              pageJson([likeJson(500, 'Asha')], total: 1),
            );
          }
          return _page(r, ids);
        });
        bloc.add(const LikesStarted());
        await loaded();
        bloc.add(const LikesLoadMoreRequested());
        await loaded((s) => s.loadingMore);

        bloc.add(const LikesQueryChanged('Asha'));
        final state = await loaded((s) => s.query == 'Asha');
        expect(state.items.single.profile.id, 500);
        expect(state.hasMore, isFalse);

        gate.complete();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final now = bloc.state as LikesLoaded;
        expect(now.items.map((l) => l.profile.id), [500]);
        expect(now.query, 'Asha');
      });

      test('realtime merges page one and keeps the loaded rows', () async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        bloc.add(const LikesStarted());
        await loaded();
        bloc.add(const LikesLoadMoreRequested());
        await loaded((s) => s.items.length == 48);

        // A new like arrives at the top; the old page-1 tail shifts down.
        ids.insert(0, 1000);
        kit.pushUpdate(['home']);
        final state = await loaded((s) => s.items.first.profile.id == 1000);
        expect(state.items.map((l) => l.profile.id), [
          1000,
          for (var i = 1; i <= 48; i++) i,
        ]);
        expect(state.total, 61);
      });

      test('a failed realtime merge is silent', () async {
        var calls = 0;
        kit.adapter.on('GET', '/home/likes-received', (r) {
          calls++;
          return calls == 1
              ? _page(r, [1, 2, 3])
              : FakeResponse.json(500, {'message': 'Boom.'});
        });
        bloc.add(const LikesStarted());
        await loaded();
        kit.pushUpdate(['home']);
        await _letRealtimeArrive();
        expect(calls, 2);
        final state = bloc.state as LikesLoaded;
        expect(state.items, hasLength(3));
        expect(state.loadFailure, isNull);
      });

      test('a failed reload of the same search keeps the list', () async {
        var calls = 0;
        kit.adapter.on('GET', '/home/likes-received', (r) {
          calls++;
          return calls == 1
              ? _page(r, [1, 2, 3])
              : FakeResponse.json(500, {'message': 'Boom.'});
        });
        bloc.add(const LikesStarted());
        await loaded();
        final done = Completer<void>();
        bloc.add(LikesRefreshRequested(done: done));
        await done.future;
        final state = bloc.state as LikesLoaded;
        expect(state.items, hasLength(3));
        expect(state.loadFailure, isNotNull);
      });

      test('a blocked member leaves the list and the total', () async {
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, [1, 2]));
        bloc.add(const LikesStarted());
        await loaded();
        bloc.add(const LikesMemberRemoved(1));
        final state = await loaded((s) => s.items.length == 1);
        expect(state.items.single.profile.id, 2);
        expect(state.total, 1);
      });

      test('240 likes over 10 pages arrive without duplicates', () async {
        final ids = [for (var i = 1; i <= 240; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        bloc.add(const LikesStarted());
        await loaded();
        for (var page = 2; page <= 10; page++) {
          bloc.add(const LikesLoadMoreRequested());
          await loaded((s) => s.items.length == page * _perPage);
        }
        final state = bloc.state as LikesLoaded;
        expect(state.items.map((l) => l.profile.id), ids);
        expect(state.hasMore, isFalse);
        expect(sent(), hasLength(10));
      });
    });
  }
}
