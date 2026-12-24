// Story viewers: first page, paging without duplicates, failures and retry.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/stories/viewers/presentation/bloc/story_viewers_bloc.dart';
import 'package:luvzy_app/modules/stories/viewers/presentation/bloc/story_viewers_event.dart';
import 'package:luvzy_app/modules/stories/viewers/presentation/bloc/story_viewers_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late StoryViewersBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    bloc = stories.viewersBloc();
  });
  tearDown(() async {
    await bloc.close();
    await stories.dispose();
    await kit.dispose();
  });

  List<Map<String, Object?>> rows(int from, int count) => [
    for (var i = 0; i < count; i++) viewerJson(from - i, 'Member ${from - i}'),
  ];

  Future<StoryViewersLoaded> open() async {
    final loaded = bloc.stream.firstWhere((s) => s is StoryViewersLoaded);
    bloc.add(const StoryViewersStarted(11));
    return await loaded as StoryViewersLoaded;
  }

  test('loads the first page: loading, then loaded with the total', () async {
    kit.adapter.reply(
      'GET',
      '/home/stories/11/viewers',
      200,
      viewersPageJson([
        viewerJson(2, 'Aman', reaction: '❤️', photo: 'https://x.test/p.jpg'),
        viewerJson(1, 'Bela'),
      ], total: 2),
    );
    final states = <StoryViewersState>[];
    final sub = bloc.stream.listen(states.add);
    final loaded = await open();
    await sub.cancel();
    expect(states.first, isA<StoryViewersLoading>());
    expect(loaded.total, 2);
    expect(loaded.hasMore, isFalse);
    expect(loaded.items.map((v) => v.name), ['Aman', 'Bela']);
    expect(loaded.items.first.reaction, '❤️');
    expect(loaded.items.last.reaction, isNull);
    expect(loaded.items.last.photoUrl, isNull);
    expect(loaded.items.first.viewedAt, isNotNull);
  });

  test('the total comes from the endpoint, not the loaded rows', () async {
    kit.adapter.reply(
      'GET',
      '/home/stories/11/viewers',
      200,
      viewersPageJson([viewerJson(1, 'Aman')], total: 56),
    );
    expect((await open()).total, 56);
  });

  test(
    'pages in the next page without duplicates and stops at the end',
    () async {
      final asked = <int>[];
      kit.adapter.on('GET', '/home/stories/11/viewers', (request) async {
        final page = int.parse(request.uri.queryParameters['page'] ?? '1');
        asked.add(page);
        return FakeResponse.json(
          200,
          viewersPageJson(
            // Page 2 repeats the last row of page 1.
            page == 1 ? rows(40, 20) : [...rows(21, 1), ...rows(20, 5)],
            page: page,
            lastPage: 2,
            total: 25,
          ),
        );
      });
      final first = await open();
      expect(first.items, hasLength(20));
      expect(first.hasMore, isTrue);
      final more = bloc.stream.firstWhere(
        (s) => s is StoryViewersLoaded && !s.loadingMore && s.items.length > 20,
      );
      bloc.add(const StoryViewersLoadMoreRequested());
      final done = await more as StoryViewersLoaded;
      expect(done.items, hasLength(25));
      expect(done.hasMore, isFalse);
      bloc.add(const StoryViewersLoadMoreRequested());
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(asked, [1, 2]);
    },
  );

  test('a failed first page emits failure and retry loads it', () async {
    kit.adapter.reply('GET', '/home/stories/11/viewers', 500, {
      'message': 'Boom.',
    });
    final failed = bloc.stream.firstWhere((s) => s is StoryViewersFailure);
    bloc.add(const StoryViewersStarted(11));
    expect(
      (await failed as StoryViewersFailure).failure.serverMessage,
      'Boom.',
    );
    kit.adapter.reply(
      'GET',
      '/home/stories/11/viewers',
      200,
      viewersPageJson([viewerJson(1, 'Aman')]),
    );
    final loaded = bloc.stream.firstWhere((s) => s is StoryViewersLoaded);
    bloc.add(const StoryViewersRetried());
    expect((await loaded as StoryViewersLoaded).items, hasLength(1));
  });

  test('a failed next page keeps the rows and retry appends it', () async {
    var fail = true;
    kit.adapter.on('GET', '/home/stories/11/viewers', (request) async {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      if (page == 2 && fail) return FakeResponse.json(500, {'message': 'x'});
      return FakeResponse.json(
        200,
        viewersPageJson(
          page == 1 ? rows(30, 20) : rows(10, 5),
          page: page,
          lastPage: 2,
          total: 25,
        ),
      );
    });
    await open();
    final failed = bloc.stream.firstWhere(
      (s) => s is StoryViewersLoaded && s.loadMoreFailure != null,
    );
    bloc.add(const StoryViewersLoadMoreRequested());
    final failedState = await failed as StoryViewersLoaded;
    expect(failedState.items, hasLength(20));
    fail = false;
    final retried = bloc.stream.firstWhere(
      (s) => s is StoryViewersLoaded && s.items.length == 25,
    );
    bloc.add(const StoryViewersLoadMoreRequested(retry: true));
    expect((await retried as StoryViewersLoaded).loadMoreFailure, isNull);
  });
}
