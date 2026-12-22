// Port of the StoriesNotifier scenarios of test/stories_test.dart (grouping,
// refused feed with a profile hint) plus loading rules of the rail.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_activity.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_state.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late StoriesRailBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    bloc = stories.railBloc();
  });
  tearDown(() async {
    await bloc.close();
    await stories.dispose();
    await kit.dispose();
  });

  Future<StoriesRailLoaded> start() async {
    final loaded = bloc.stream.firstWhere((s) => s is StoriesRailLoaded);
    bloc.add(const StoriesRailStarted());
    return await loaded as StoriesRailLoaded;
  }

  test(
    'groups other authors, puts followed first and keeps own separate',
    () async {
      stories.replyStories(
        feed: [
          storyJson(1, 9, 'Ana'),
          storyJson(2, 8, 'Mira', following: true, viewed: true),
          storyJson(3, 9, 'Ana'),
          storyJson(4, 1, 'Test User', mine: true),
        ],
        mine: [storyJson(4, 1, 'Test User', mine: true)],
      );
      final states = <StoriesRailState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      final loaded = await start();
      expect(states.first, isA<StoriesRailLoading>());
      expect(loaded.groups.map((g) => g.author.name), ['Mira', 'Ana']);
      expect(loaded.groups[1].stories.map((s) => s.id), [1, 3]);
      expect(loaded.groups[0].viewed, isTrue);
      expect(loaded.groups[1].viewed, isFalse);
      expect(loaded.own!.stories.single.id, 4);
      expect(loaded.profileIncomplete, isFalse);
      expect(loaded.feedFailure, isNull);
      expect(loaded.settings.usable, isTrue);
    },
  );

  test(
    'a refused feed still shows the own stories with a profile hint',
    () async {
      stories.replyStories(mine: [storyJson(4, 1, 'Test', mine: true)]);
      kit.adapter.reply('GET', '/home/stories', 403, {'message': 'x'});
      final loaded = await start();
      expect(loaded.groups, isEmpty);
      expect(loaded.profileIncomplete, isTrue);
      expect(loaded.feedFailure?.kind, FailureKind.forbidden);
      expect(loaded.own!.stories, hasLength(1));
    },
  );

  test(
    'both calls refused with 403 or 404 load with a profile hint and no stories',
    () async {
      stories.replyStories();
      kit.adapter
        ..reply('GET', '/home/stories', 404, {'message': 'x'})
        ..reply('GET', '/home/stories/mine', 403, {'message': 'x'});
      final loaded = await start();
      expect(loaded.profileIncomplete, isTrue);
      expect(loaded.groups, isEmpty);
      expect(loaded.own, isNull);
    },
  );

  test('both calls failing otherwise is a failure that can retry', () async {
    stories.replyStories();
    kit.adapter
      ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
      ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
    final failed = bloc.stream.firstWhere((s) => s is StoriesRailFailure);
    bloc.add(const StoriesRailStarted());
    final state = await failed as StoriesRailFailure;
    expect(state.failure.serverMessage, 'Boom.');

    stories.replyStories();
    final loaded = bloc.stream.firstWhere((s) => s is StoriesRailLoaded);
    bloc.add(const StoriesRailRetried());
    expect((await loaded as StoriesRailLoaded).groups, hasLength(1));
  });

  test('own stories failing does not hide the feed', () async {
    stories.replyStories();
    kit.adapter.reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
    final loaded = await start();
    expect(loaded.groups, hasLength(1));
    expect(loaded.own, isNull);
    expect(loaded.feedFailure, isNull);
  });

  test('stories switched off load with settings that are not usable', () async {
    stories.replyStories(
      settings: {'enabled': false},
      mine: [storyJson(4, 1, 'Test', mine: true)],
    );
    final loaded = await start();
    expect(loaded.settings.usable, isFalse);
  });

  test(
    'stories switched off with a refused feed load empty, not incomplete',
    () async {
      stories.replyStories(
        settings: {'enabled': false},
        mine: [storyJson(4, 1, 'Test', mine: true)],
      );
      kit.adapter.reply('GET', '/home/stories', 404, {'message': 'x'});
      final loaded = await start();
      expect(loaded.settings.enabled, isFalse);
      expect(loaded.groups, isEmpty);
      expect(loaded.own, isNull);
      expect(loaded.profileIncomplete, isFalse);
    },
  );

  test(
    'loading more dedupes by id and stops paging when a page fails',
    () async {
      kit.adapter
        ..reply('GET', '/home/stories/settings', 200, {'enabled': true})
        ..reply('GET', '/home/stories/mine', 200, {'data': []})
        ..on('GET', '/home/stories', (request) {
          final cursor = request.uri.queryParameters['cursor'];
          if (cursor == null) {
            return FakeResponse.json(200, {
              'data': [storyJson(1, 9, 'Ana')],
              'next_cursor': 'c1',
            });
          }
          if (cursor == 'c1') {
            return FakeResponse.json(200, {
              'data': [storyJson(1, 9, 'Ana'), storyJson(2, 8, 'Mira')],
              'next_cursor': 'c2',
            });
          }
          return FakeResponse.json(500, {'message': 'Boom.'});
        });
      final first = await start();
      expect(first.nextCursor, 'c1');

      var next = bloc.stream.firstWhere(
        (s) => s is StoriesRailLoaded && !s.loadingMore && s.groups.length == 2,
      );
      bloc.add(const StoriesRailMoreRequested());
      var loaded = await next as StoriesRailLoaded;
      expect(loaded.groups.map((g) => g.author.name), ['Ana', 'Mira']);
      expect(loaded.groups[0].stories, hasLength(1));
      expect(loaded.nextCursor, 'c2');

      next = bloc.stream.firstWhere(
        (s) => s is StoriesRailLoaded && !s.loadingMore,
      );
      bloc.add(const StoriesRailMoreRequested());
      loaded = await next as StoriesRailLoaded;
      expect(loaded.nextCursor, isNull);
      expect(loaded.groups, hasLength(2));

      final before = kit.adapter.sent('GET', '/home/stories').length;
      bloc.add(const StoriesRailMoreRequested());
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('GET', '/home/stories'), hasLength(before));
    },
  );

  test('seen, deleted and published stories update the rail', () async {
    stories.replyStories(
      feed: [storyJson(1, 9, 'Ana'), storyJson(2, 8, 'Mira')],
      mine: [storyJson(4, 1, 'Me', mine: true)],
    );
    final first = await start();
    expect(first.groups.first.viewed, isFalse);

    var next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.groups.first.viewed,
    );
    stories.reportActivity(const StoryViewed(1));
    expect((await next as StoriesRailLoaded).groups.first.viewed, isTrue);

    next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.groups.length == 1,
    );
    stories.reportActivity(const StoryDeleted(2));
    expect((await next as StoriesRailLoaded).groups.single.author.name, 'Ana');

    next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.own?.stories.length == 2,
    );
    kit.adapter.reply('GET', '/home/stories/mine', 200, {
      'data': [
        storyJson(5, 1, 'Me', mine: true),
        storyJson(4, 1, 'Me', mine: true),
      ],
    });
    stories.reportActivity(const StoryPublished(5));
    expect((await next as StoriesRailLoaded).own!.stories.map((s) => s.id), [
      4,
      5,
    ]);

    next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.own?.stories.length == 1,
    );
    stories.reportActivity(const StoryDeleted(5));
    expect((await next as StoriesRailLoaded).own!.stories.single.id, 4);
  });

  test('the daily upload count follows deletes and new stories', () async {
    stories.replyStories(
      mine: [storyJson(4, 1, 'Me', mine: true)],
      settings: {'enabled': true, 'submissions_remaining_today': 0},
    );
    final first = await start();
    expect(first.settings.canAddToday, isFalse);

    // Deleting a story frees its upload: Add story comes back at once.
    kit.adapter.reply('GET', '/home/stories/settings', 200, {
      'enabled': true,
      'submissions_remaining_today': 1,
    });
    var next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.settings.canAddToday,
    );
    stories.reportActivity(const StoryDeleted(4));
    expect((await next as StoriesRailLoaded).own, isNull);

    // Posting the last one hides it again.
    kit.adapter
      ..reply('GET', '/home/stories/settings', 200, {
        'enabled': true,
        'submissions_remaining_today': 0,
      })
      ..reply('GET', '/home/stories/mine', 200, {
        'data': [storyJson(6, 1, 'Me', mine: true)],
      });
    next = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && !s.settings.canAddToday,
    );
    stories.reportActivity(const StoryPublished(6));
    expect((await next as StoriesRailLoaded).own!.stories.single.id, 6);
  });

  test(
    'a realtime change reloads and a failed background reload keeps the rail',
    () async {
      stories.replyStories();
      final first = await start();
      expect(first.groups, hasLength(1));

      stories.replyStories(
        feed: [storyJson(1, 9, 'Ana'), storyJson(2, 8, 'Mira')],
      );
      final next = bloc.stream.firstWhere(
        (s) => s is StoriesRailLoaded && s.groups.length == 2,
      );
      kit.pushUpdate(['stories']);
      expect(await next, isA<StoriesRailLoaded>());

      kit.adapter
        ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
        ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
      final done = Completer<void>();
      bloc.add(StoriesRailRefreshRequested(done: done));
      await done.future;
      final state = bloc.state as StoriesRailLoaded;
      expect(state.groups, hasLength(2));
      expect(state.feedFailure, isNull);
    },
  );

  test('a failed background reload during a load-more clears loadingMore and '
      'paging works again', () async {
    var feedDown = false;
    final arrived = Completer<void>();
    final release = Completer<void>();
    kit.adapter
      ..reply('GET', '/home/stories/settings', 200, {'enabled': true})
      ..on('GET', '/home/stories/mine', (_) {
        if (feedDown) return FakeResponse.json(500, {'message': 'Boom.'});
        return FakeResponse.json(200, {'data': []});
      })
      ..on('GET', '/home/stories', (request) async {
        if (feedDown) return FakeResponse.json(500, {'message': 'Boom.'});
        final cursor = request.uri.queryParameters['cursor'];
        if (cursor == null) {
          return FakeResponse.json(200, {
            'data': [storyJson(1, 9, 'Ana')],
            'next_cursor': 'c1',
          });
        }
        // Page requests are held open until released.
        if (!arrived.isCompleted) arrived.complete();
        await release.future;
        return FakeResponse.json(200, {
          'data': [storyJson(2, 8, 'Mira')],
          'next_cursor': null,
        });
      });
    final first = await start();
    expect(first.nextCursor, 'c1');

    final loadingMore = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && s.loadingMore,
    );
    bloc.add(const StoriesRailMoreRequested());
    await loadingMore;
    await arrived.future.timeout(const Duration(seconds: 5));

    // A background reload fails on both calls while the page is pending.
    feedDown = true;
    final done = Completer<void>();
    bloc.add(StoriesRailRefreshRequested(done: done));
    await done.future.timeout(const Duration(seconds: 5));
    final stuck = bloc.state as StoriesRailLoaded;
    expect(stuck.loadingMore, isFalse);
    expect(stuck.groups, hasLength(1));
    expect(stuck.nextCursor, 'c1');

    // The superseded page answers and is dropped; paging works again.
    release.complete();
    feedDown = false;
    final more = bloc.stream.firstWhere(
      (s) => s is StoriesRailLoaded && !s.loadingMore && s.groups.length == 2,
    );
    bloc.add(const StoriesRailMoreRequested());
    final loaded =
        await more.timeout(const Duration(seconds: 5)) as StoriesRailLoaded;
    expect(loaded.groups.map((g) => g.author.name), ['Ana', 'Mira']);
    expect(loaded.nextCursor, isNull);
  });

  test(
    'refresh completes its completer and a second start is ignored',
    () async {
      stories.replyStories();
      await start();
      final done = Completer<void>();
      bloc.add(StoriesRailRefreshRequested(done: done));
      await done.future.timeout(const Duration(seconds: 2));
      final requests = kit.adapter.sent('GET', '/home/stories').length;
      bloc.add(const StoriesRailStarted());
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('GET', '/home/stories'), hasLength(requests));
    },
  );

  group('recheck on resume or Home reselect', () {
    late DateTime clock;

    setUp(() async {
      clock = DateTime(2026, 12, 20, 10);
      await bloc.close();
      bloc = stories.railBloc(now: () => clock);
    });

    int settingsRequests() =>
        kit.adapter.sent('GET', '/home/stories/settings').length;

    test('is throttled to once per 30 seconds', () async {
      stories.replyStories();
      await start();
      final base = settingsRequests();
      bloc.add(const StoriesRailRecheckRequested());
      await pumpEventQueue();
      expect(settingsRequests(), base);

      clock = clock.add(const Duration(seconds: 31));
      bloc.add(const StoriesRailRecheckRequested());
      await pumpEventQueue();
      expect(settingsRequests(), base + 1);

      clock = clock.add(const Duration(seconds: 10));
      bloc.add(const StoriesRailRecheckRequested());
      await pumpEventQueue();
      expect(settingsRequests(), base + 1);

      clock = clock.add(const Duration(seconds: 21));
      bloc.add(const StoriesRailRecheckRequested());
      await pumpEventQueue();
      expect(settingsRequests(), base + 2);
    });

    test('switched off meanwhile: reloads and hides the rail', () async {
      stories.replyStories();
      final first = await start();
      expect(first.groups, isNotEmpty);
      stories.replyStories(
        settings: const {'enabled': false, 'comments_enabled': true},
      );
      clock = clock.add(const Duration(seconds: 31));
      final off = bloc.stream.firstWhere(
        (s) => s is StoriesRailLoaded && !s.settings.enabled,
      );
      bloc.add(const StoriesRailRecheckRequested());
      final loaded = await off.timeout(const Duration(seconds: 5));
      expect((loaded as StoriesRailLoaded).groups, isEmpty);
      expect(loaded.profileIncomplete, isFalse);
    });

    test('switched back on: reloads the feed', () async {
      stories.replyStories(
        settings: const {'enabled': false, 'comments_enabled': true},
      );
      await start();
      stories.replyStories();
      clock = clock.add(const Duration(seconds: 31));
      final on = bloc.stream.firstWhere(
        (s) => s is StoriesRailLoaded && s.settings.enabled,
      );
      bloc.add(const StoriesRailRecheckRequested());
      final loaded = await on.timeout(const Duration(seconds: 5));
      expect((loaded as StoriesRailLoaded).groups, isNotEmpty);
    });

    test('a failed recheck keeps what is on screen', () async {
      stories.replyStories();
      await start();
      kit.adapter.reply('GET', '/home/stories/settings', 500, {'message': 'x'});
      clock = clock.add(const Duration(seconds: 31));
      bloc.add(const StoriesRailRecheckRequested());
      await pumpEventQueue();
      expect(bloc.state, isA<StoriesRailLoaded>());
      expect((bloc.state as StoriesRailLoaded).groups, isNotEmpty);
    });
  });

  test(
    'a stories_disabled feed hides the rail without a profile hint',
    () async {
      stories.replyStories();
      kit.adapter.reply('GET', '/home/stories', 404, {
        'message': 'Stories are unavailable.',
        'code': 'stories_disabled',
      });
      kit.adapter.reply('GET', '/home/stories/settings', 500, {'message': 'x'});
      final loaded = await start();
      expect(loaded.settings.enabled, isFalse);
      expect(loaded.profileIncomplete, isFalse);
      expect(loaded.feedFailure, isNull);
      expect(loaded.groups, isEmpty);
    },
  );

  test('a plain 404 feed is still a profile hint', () async {
    stories.replyStories();
    kit.adapter.reply('GET', '/home/stories', 404, {'message': 'x'});
    final loaded = await start();
    expect(loaded.profileIncomplete, isTrue);
    expect(loaded.settings.enabled, isTrue);
  });
}
