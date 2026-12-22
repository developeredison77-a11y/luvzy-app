// Port of the story viewer scenarios of test/stories_test.dart (open a story,
// view once, react, revert on failure) at the bloc level, plus report,
// delete and navigation rules.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_activity.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_report.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_bloc.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_event.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_state.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late ViewerBloc bloc;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    bloc = stories.viewerBloc();
  });
  tearDown(() async {
    await bloc.close();
    await stories.dispose();
    await kit.dispose();
  });

  Future<ViewerReady> open(int id) async {
    final ready = bloc.stream.firstWhere((s) => s is ViewerReady);
    bloc.add(ViewerStarted(id));
    return await ready as ViewerReady;
  }

  Future<ViewerState> after(
    ViewerEvent event,
    bool Function(ViewerState) test,
  ) {
    final next = bloc.stream.firstWhere(test);
    bloc.add(event);
    return next;
  }

  test(
    'opens on the story asked for, marks it seen once and reports it',
    () async {
      stories.replyStories(
        feed: [storyJson(11, 9, 'Ana'), storyJson(12, 9, 'Ana')],
      );
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      final seen = stories.repository.watchActivity().first;
      final ready = await open(11);
      expect(ready.story.id, 11);
      expect(ready.own, isFalse);
      expect(await seen, const StoryViewed(11));
      expect(kit.adapter.sent('POST', '/home/stories/11/view'), hasLength(1));
    },
  );

  test('opens a member story in the middle of a group and moves on', () async {
    stories.replyStories(
      feed: [
        storyJson(11, 9, 'Ana'),
        storyJson(12, 9, 'Ana'),
        storyJson(21, 8, 'Mira', following: true),
      ],
    );
    kit.adapter
      ..reply('POST', '/home/stories/12/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/21/view', 200, {'viewed': true});
    // Mira is followed so her group plays first; Ana's second story is
    // reached by opening on it.
    final ready = await open(12);
    expect(ready.groupIndex, 1);
    expect(ready.frame, 1);
    expect(ready.story.id, 12);

    final previous =
        await after(
              const ViewerPreviousRequested(),
              (s) => s is ViewerReady && s.story.id == 11,
            )
            as ViewerReady;
    expect(previous.frame, 0);
    final backAcross =
        await after(
              const ViewerPreviousRequested(),
              (s) => s is ViewerReady && s.story.id == 21,
            )
            as ViewerReady;
    expect(backAcross.groupIndex, 0);
    // Nothing before the first story.
    bloc.add(const ViewerPreviousRequested());
    await Future<void>.delayed(Duration.zero);
    expect((bloc.state as ViewerReady).story.id, 21);

    await after(
      const ViewerNextRequested(),
      (s) => s is ViewerReady && s.story.id == 11,
    );
    await after(
      const ViewerNextRequested(),
      (s) => s is ViewerReady && s.story.id == 12,
    );
    expect(
      await after(const ViewerNextRequested(), (s) => s is ViewerFinished),
      isA<ViewerFinished>(),
    );
  });

  test('plays the own stories oldest first', () async {
    stories.replyStories(
      feed: [],
      mine: [
        storyJson(5, 1, 'Me', mine: true),
        storyJson(4, 1, 'Me', mine: true),
      ],
    );
    final ready = await open(4);
    expect(ready.own, isTrue);
    expect(ready.group.stories.map((s) => s.id), [4, 5]);
    expect(kit.adapter.sent('POST', '/home/stories/4/view'), isEmpty);
  });

  test('a story that is gone is unavailable', () async {
    stories.replyStories();
    final gone = bloc.stream.firstWhere((s) => s is ViewerUnavailable);
    bloc.add(const ViewerStarted(999));
    expect(await gone, isA<ViewerUnavailable>());
  });

  test('both calls failing is a failure that can retry', () async {
    stories.replyStories();
    kit.adapter
      ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
      ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
    final failed = bloc.stream.firstWhere((s) => s is ViewerFailure);
    bloc.add(const ViewerStarted(11));
    expect((await failed as ViewerFailure).failure.serverMessage, 'Boom.');

    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    final ready = bloc.stream.firstWhere((s) => s is ViewerReady);
    bloc.add(const ViewerRetried());
    expect((await ready as ViewerReady).story.id, 11);
  });

  test('react updates the story and a refused reaction reverts', () async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('PUT', '/home/stories/11/reaction', 200, {
        'active': true,
        'reaction': '😍',
        'reaction_count': 9,
      });
    await open(11);
    final saved =
        await after(
              const ViewerReactionRequested('😍'),
              (s) => s is ViewerReacted,
            )
            as ViewerReacted;
    expect(saved.story.reaction, '😍');
    expect(saved.story.engagement.reactionCount, 9);
    expect(saved.removed, isFalse);
    expect(kit.adapter.sent('PUT', '/home/stories/11/reaction').single.json, {
      'reaction': '😍',
      'active': true,
    });

    kit.adapter.reply('PUT', '/home/stories/11/reaction', 403, {
      'message': 'Story reactions are disabled.',
    });
    final failed =
        await after(
              const ViewerReactionRequested('🔥'),
              (s) => s is ViewerActionFailed,
            )
            as ViewerActionFailed;
    expect(failed.action, ViewerAction.react);
    expect(failed.actionFailure.serverMessage, 'Story reactions are disabled.');
    expect(failed.story.reaction, '😍');
  });

  test('reacting with the same emoji again removes the reaction', () async {
    stories.replyStories(feed: [storyJson(11, 9, 'Ana', reaction: '🔥')]);
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('PUT', '/home/stories/11/reaction', 200, {
        'active': false,
        'reaction': null,
        'reaction_count': 0,
      });
    await open(11);
    final removed =
        await after(
              const ViewerReactionRequested('🔥'),
              (s) => s is ViewerReacted,
            )
            as ViewerReacted;
    expect(removed.removed, isTrue);
    expect(removed.story.reaction, isNull);
    expect(kit.adapter.sent('PUT', '/home/stories/11/reaction').single.json, {
      'reaction': null,
      'active': false,
    });
  });

  test('reactions switched off are ignored', () async {
    stories.replyStories(
      settings: {'enabled': true, 'reactions_enabled': false},
    );
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await open(11);
    bloc.add(const ViewerReactionRequested('🔥'));
    await Future<void>.delayed(Duration.zero);
    expect(kit.adapter.sent('PUT', '/home/stories/11/reaction'), isEmpty);
  });

  test('a report carries what the server answered', () async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/11/reports', 201, {
        'message': 'Thanks, we will look.',
        'duplicate': false,
      });
    await open(11);
    final reported =
        await after(
              const ViewerReportRequested(StoryReportCategory.spam),
              (s) => s is ViewerReported,
            )
            as ViewerReported;
    expect(reported.result.message, 'Thanks, we will look.');
    expect(reported.duplicate, isFalse);
    expect(kit.adapter.sent('POST', '/home/stories/11/reports').single.json, {
      'category': 'spam',
    });

    kit.adapter.reply('POST', '/home/stories/11/reports', 200, {
      'duplicate': true,
    });
    final again =
        await after(
              const ViewerReportRequested(StoryReportCategory.spam),
              (s) => s is ViewerReported && s.duplicate,
            )
            as ViewerReported;
    expect(again.result.message, isNull);
  });

  test('a refused report fails with the reason', () async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/11/reports', 429, {
        'message': 'Slow down.',
      });
    await open(11);
    final failed =
        await after(
              const ViewerReportRequested(StoryReportCategory.other),
              (s) => s is ViewerActionFailed,
            )
            as ViewerActionFailed;
    expect(failed.action, ViewerAction.report);
    expect(failed.actionFailure.kind, FailureKind.rateLimited);
  });

  test('deleting an own story removes it and the last one closes', () async {
    stories.replyStories(
      feed: [],
      mine: [
        storyJson(5, 1, 'Me', mine: true),
        storyJson(4, 1, 'Me', mine: true),
      ],
    );
    kit.adapter
      ..reply('DELETE', '/home/stories/4', 200, {'message': 'Deleted.'})
      ..reply('DELETE', '/home/stories/5', 200, {'message': 'Deleted.'});
    await open(4);
    final deleted = stories.repository.watchActivity().first;
    final state =
        await after(
              const ViewerDeleteRequested(),
              (s) => s is ViewerStoryDeleted,
            )
            as ViewerStoryDeleted;
    expect(state.story.id, 5);
    expect(await deleted, const StoryDeleted(4));
    expect(
      await after(const ViewerDeleteRequested(), (s) => s is ViewerFinished),
      isA<ViewerFinished>(),
    );
  });

  test('comments added elsewhere change the count on screen', () async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    final ready = await open(11);
    expect(ready.story.engagement.commentCount, 2);
    final next = bloc.stream.firstWhere(
      (s) => s is ViewerReady && s.story.engagement.commentCount == 3,
    );
    stories.reportActivity(const StoryCommentsChanged(11, 1));
    expect(await next, isA<ViewerReady>());
  });

  test('a realtime change brings new counts and keeps the seen mark', () async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await open(11);
    final fresh = storyJson(11, 9, 'Ana', caption: 'Golden hour');
    fresh['reaction_count'] = 7;
    stories.replyStories(feed: [fresh]);
    final next = bloc.stream.firstWhere(
      (s) => s is ViewerReady && s.story.engagement.reactionCount == 7,
    );
    kit.pushUpdate(['stories']);
    final ready = await next as ViewerReady;
    expect(ready.story.viewed, isTrue);
  });

  group('stories switched off while the viewer is open', () {
    test('settings off on refresh closes with ViewerStoriesDisabled', () async {
      stories.replyStories(feed: [storyJson(11, 9, 'Ana')]);
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await open(11);
      stories.replyStories(
        settings: const {'enabled': false, 'comments_enabled': true},
      );
      final next = await after(
        const ViewerRefreshRequested(),
        (s) => s is ViewerStoriesDisabled,
      );
      expect(next, isA<ViewerStoriesDisabled>());
    });

    test('a stories_disabled feed on refresh does the same', () async {
      stories.replyStories(feed: [storyJson(11, 9, 'Ana')]);
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await open(11);
      kit.adapter.reply('GET', '/home/stories', 404, {
        'message': 'x',
        'code': 'stories_disabled',
      });
      final next = await after(
        const ViewerRefreshRequested(),
        (s) => s is ViewerStoriesDisabled,
      );
      expect(next, isA<ViewerStoriesDisabled>());
    });

    test('an unreadable settings answer keeps playing', () async {
      stories.replyStories(feed: [storyJson(11, 9, 'Ana')]);
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await open(11);
      kit.adapter.reply('GET', '/home/stories/settings', 500, {'message': 'x'});
      bloc.add(const ViewerRefreshRequested());
      await pumpEventQueue();
      expect(bloc.state, isA<ViewerReady>());
    });
  });
}
