import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/domain/entities/explore.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_bloc.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

/// The Online now page's list: the explore bloc scoped to
/// [ExploreScope.onlineNow].
void main() {
  late ModuleTestKit kit;
  late DiscoveryKit discovery;
  late ExploreBloc bloc;
  final states = <ExploreState>[];

  Map<String, Object?> answer(Uri uri) {
    final page = int.parse(uri.queryParameters['page'] ?? '1');
    return pageJson(
      [
        for (final id in page == 1 ? [1, 2] : [3])
          memberJson(id, 'Member $id', online: true),
      ],
      page: page,
      last: 2,
      total: 3,
    );
  }

  setUp(() {
    kit = ModuleTestKit();
    discovery = DiscoveryKit(kit);
    states.clear();
    bloc = discovery.exploreBloc(ExploreScope.onlineNow);
    bloc.stream.listen(states.add);
    kit.adapter.on(
      'GET',
      '/home/explore',
      (request) => FakeResponse.json(200, answer(request.uri)),
    );
  });
  tearDown(() async {
    await bloc.close();
    await discovery.dispose();
    await kit.dispose();
  });

  Future<ExploreLoaded> settled() async =>
      await bloc.stream.firstWhere(
            (s) =>
                s is ExploreLoaded &&
                !s.loadingMore &&
                !s.refreshing &&
                s is! ExploreActionFailed,
          )
          as ExploreLoaded;

  test('first page asks for online members, 24 per page', () async {
    bloc.add(const ExploreStarted());
    final loaded = await settled();
    expect(loaded.items.map((m) => m.id), [1, 2]);
    expect(loaded.hasMore, isTrue);
    final query = kit.adapter.sent('GET', '/home/explore').single.uri;
    expect(query.queryParameters['online_only'], '1');
    expect(query.queryParameters['per_page'], '24');
    expect(query.queryParameters['page'], '1');
  });

  test('load more appends the next page once', () async {
    bloc.add(const ExploreStarted());
    await settled();
    bloc.add(const ExploreLoadMoreRequested());
    bloc.add(const ExploreLoadMoreRequested());
    final loaded =
        await bloc.stream.firstWhere(
              (s) => s is ExploreLoaded && s.items.length == 3,
            )
            as ExploreLoaded;
    expect(loaded.items.map((m) => m.id), [1, 2, 3]);
    expect(loaded.hasMore, isFalse);
    expect(kit.adapter.sent('GET', '/home/explore'), hasLength(2));
  });

  test('refresh keeps the members on screen', () async {
    bloc.add(const ExploreStarted());
    await settled();
    states.clear();
    final done = Completer<void>();
    bloc.add(ExploreRefreshRequested(done: done));
    await done.future;
    expect(states.whereType<ExploreLoading>(), isEmpty);
    expect(kit.adapter.sent('GET', '/home/explore'), hasLength(2));
  });

  test('a filter change restarts at page one with the filters', () async {
    bloc.add(const ExploreStarted());
    await settled();
    bloc.add(const ExploreLoadMoreRequested());
    await bloc.stream.firstWhere(
      (s) => s is ExploreLoaded && s.items.length == 3,
    );
    bloc.add(
      const ExploreFiltersChanged(
        ExploreFilters(query: 'mi', ageRange: '18-24', actions: ['video']),
      ),
    );
    final loaded = await settled();
    expect(loaded.hasMore, isTrue);
    expect(loaded.items.map((m) => m.id), [1, 2]);
    final query = kit.adapter.sent('GET', '/home/explore').last.uri;
    expect(query.queryParameters['page'], '1');
    expect(query.queryParameters['q'], 'mi');
    expect(query.queryParameters['age_range'], '18-24');
    expect(query.queryParameters['online_only'], '1');
    expect(query.query, contains('video'));
  });

  test('a failed first page is a failure state', () async {
    kit.adapter.reply('GET', '/home/explore', 500, {'message': 'boom'});
    bloc.add(const ExploreStarted());
    final failed = await bloc.stream.firstWhere((s) => s is ExploreFailure);
    expect(failed.scope, ExploreScope.onlineNow);
  });

  test('a blocked member leaves the list', () async {
    bloc.add(const ExploreStarted());
    await settled();
    bloc.add(const ExploreMemberRemoved(1));
    final loaded =
        await bloc.stream.firstWhere(
              (s) => s is ExploreLoaded && s.items.length == 1,
            )
            as ExploreLoaded;
    expect(loaded.items.single.id, 2);
  });

  test('like toggles on a girl and she stays listed', () async {
    kit.adapter.reply('PUT', '/home/interactions/1', 200, {'ok': true});
    bloc.add(const ExploreStarted());
    final loaded = await settled();
    bloc.add(ExploreInterestToggled(loaded.items.first));
    final done =
        await bloc.stream.firstWhere(
              (s) =>
                  s is ExploreLoaded &&
                  s.pending.isEmpty &&
                  s.items.first.liked == true,
            )
            as ExploreLoaded;
    expect(done.items.map((m) => m.id), [1, 2]);
    final request = kit.adapter.sent('PUT', '/home/interactions/1').single;
    expect(jsonDecode('${request.body}'), {'type': 'like', 'active': true});
  });
}
