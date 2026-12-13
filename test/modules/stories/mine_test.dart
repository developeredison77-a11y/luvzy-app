// The member's own stories: statuses, delete, realtime refresh and the page.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_activity.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_bloc.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_event.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_state.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/pages/my_stories_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
  });
  tearDown(() async {
    AppToast.dismiss();
    await stories.dispose();
    await kit.dispose();
  });

  void replyMine(List<Map<String, Object?>> mine) =>
      kit.adapter.reply('GET', '/home/stories/mine', 200, {'data': mine});

  group('bloc', () {
    late MineBloc bloc;
    setUp(() => bloc = stories.mineBloc());
    tearDown(() => bloc.close());

    Future<MineLoaded> start() async {
      final loaded = bloc.stream.firstWhere((s) => s is MineLoaded);
      bloc.add(const MineStarted());
      return await loaded as MineLoaded;
    }

    test('loads the stories with their status', () async {
      replyMine([
        storyJson(5, 1, 'Me', mine: true),
        storyJson(4, 1, 'Me', mine: true, status: 'pending'),
      ]);
      final loaded = await start();
      expect(loaded.stories.map((s) => s.id), [5, 4]);
    });

    test('a failed load can retry', () async {
      kit.adapter.reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
      final failed = bloc.stream.firstWhere((s) => s is MineFailure);
      bloc.add(const MineStarted());
      expect((await failed as MineFailure).failure.serverMessage, 'Boom.');
      replyMine([]);
      final loaded = bloc.stream.firstWhere((s) => s is MineLoaded);
      bloc.add(const MineRetried());
      expect((await loaded as MineLoaded).stories, isEmpty);
    });

    test('delete removes the story and tells the rest of the app', () async {
      replyMine([storyJson(5, 1, 'Me', mine: true)]);
      final loaded = await start();
      kit.adapter.reply('DELETE', '/home/stories/5', 200, {
        'message': 'Story deleted.',
      });
      final activity = stories.repository.watchActivity().first;
      final next = bloc.stream.firstWhere((s) => s is MineStoryDeleted);
      bloc.add(MineDeleteRequested(loaded.stories.single));
      final deleted = await next as MineStoryDeleted;
      expect(deleted.stories, isEmpty);
      expect(deleted.deleting, isEmpty);
      expect(await activity, const StoryDeleted(5));
    });

    test('a refused delete keeps the story and says why', () async {
      replyMine([storyJson(5, 1, 'Me', mine: true)]);
      final loaded = await start();
      kit.adapter.reply('DELETE', '/home/stories/5', 403, {
        'message': 'Not yours.',
      });
      final next = bloc.stream.firstWhere((s) => s is MineDeleteFailed);
      bloc.add(MineDeleteRequested(loaded.stories.single));
      final failed = await next as MineDeleteFailed;
      expect(failed.stories, hasLength(1));
      expect(failed.deleting, isEmpty);
      expect(failed.failure.serverMessage, 'Not yours.');
    });

    test('a realtime change and a published story reload the list', () async {
      replyMine([storyJson(5, 1, 'Me', mine: true)]);
      await start();
      replyMine([
        storyJson(6, 1, 'Me', mine: true),
        storyJson(5, 1, 'Me', mine: true),
      ]);
      var next = bloc.stream.firstWhere(
        (s) => s is MineLoaded && s.stories.length == 2,
      );
      kit.pushUpdate(['stories']);
      expect(await next, isA<MineLoaded>());

      replyMine([
        storyJson(7, 1, 'Me', mine: true),
        storyJson(6, 1, 'Me', mine: true),
        storyJson(5, 1, 'Me', mine: true),
      ]);
      next = bloc.stream.firstWhere(
        (s) => s is MineLoaded && s.stories.length == 3,
      );
      stories.reportActivity(const StoryPublished(7));
      expect(await next, isA<MineLoaded>());
    });

    test('a failed background reload keeps the list and completes', () async {
      replyMine([storyJson(5, 1, 'Me', mine: true)]);
      await start();
      kit.adapter.reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
      final done = Completer<void>();
      bloc.add(MineRefreshRequested(done: done));
      await done.future.timeout(const Duration(seconds: 2));
      expect((bloc.state as MineLoaded).stories, hasLength(1));
    });
  });

  group('page', () {
    Future<GoRouter> pumpPage(WidgetTester tester) async {
      useTallScreen(tester);
      final router = await pumpRouted(
        tester,
        mediaAuth: stories.mediaAuth,
        initial: AppRoutes.myStories,
        routes: [
          GoRoute(
            path: AppRoutes.myStories,
            builder: (context, state) => BlocProvider(
              create: (_) => stories.mineBloc()..add(const MineStarted()),
              child: const MyStoriesPage(),
            ),
          ),
          stubRoute(AppRoutes.createStory, 'create page'),
          GoRoute(
            path: AppRoutes.storyViewer,
            builder: (context, state) =>
                Text('viewer ${state.pathParameters[AppRoutes.idParam]}'),
          ),
        ],
      );
      return router;
    }

    testWidgets('lists the stories with their status', (tester) async {
      replyMine([
        storyJson(5, 1, 'Me', mine: true, caption: 'Live one'),
        storyJson(4, 1, 'Me', mine: true, status: 'pending', caption: 'Wait'),
      ]);
      await pumpPage(tester);
      expect(find.text('Live one'), findsOneWidget);
      expect(find.text('Wait'), findsOneWidget);
      expect(find.text(_en.storiesViewerStatusPending), findsOneWidget);
    });

    testWidgets('a rejected story shows the admin reason', (tester) async {
      replyMine([
        storyJson(
          3,
          1,
          'Me',
          mine: true,
          status: 'rejected',
          caption: 'Nope',
          rejectionReason: 'Blurry photo',
        ),
        storyJson(2, 1, 'Me', mine: true, status: 'rejected', caption: 'Bare'),
      ]);
      await pumpPage(tester);
      expect(
        find.text(_en.storiesViewerStatusRejectedReason('Blurry photo')),
        findsOneWidget,
      );
      expect(find.text('Not approved · Blurry photo'), findsOneWidget);
      expect(find.text(_en.storiesViewerStatusRejected), findsOneWidget);
    });

    testWidgets('says honestly when there are no stories', (tester) async {
      replyMine([]);
      await pumpPage(tester);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
    });

    testWidgets('a failed load shows Retry', (tester) async {
      kit.adapter.reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
      await pumpPage(tester);
      expect(find.text('Boom.'), findsOneWidget);
      replyMine([storyJson(5, 1, 'Me', mine: true, caption: 'Live one')]);
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text('Live one'), findsOneWidget);
    });

    testWidgets('opens a public story and the add page', (tester) async {
      replyMine([
        storyJson(5, 1, 'Me', mine: true, caption: 'Live one'),
        storyJson(4, 1, 'Me', mine: true, status: 'pending', caption: 'Wait'),
      ]);
      final router = await pumpPage(tester);
      // A story awaiting review cannot be played yet.
      await tester.tap(find.text('Wait'));
      await tester.pumpAndSettle();
      expect(find.text('viewer 4'), findsNothing);
      await tester.tap(find.text('Live one'));
      await tester.pumpAndSettle();
      expect(find.text('viewer 5'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(_en.storiesOwnAddAnother));
      await tester.pumpAndSettle();
      expect(find.text('create page'), findsOneWidget);
    });

    testWidgets('delete asks first, then removes the story with a toast', (
      tester,
    ) async {
      replyMine([storyJson(5, 1, 'Me', mine: true, caption: 'Live one')]);
      kit.adapter.reply('DELETE', '/home/stories/5', 200, {
        'message': 'Story deleted.',
      });
      await pumpPage(tester);
      await tester.tap(find.byTooltip(_en.storiesDeleteConfirm));
      await tester.pumpAndSettle();
      expect(find.text(_en.storiesDeleteTitle), findsOneWidget);
      await tester.tap(find.text(_en.commonActionCancel));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('DELETE', '/home/stories/5'), isEmpty);

      await tester.tap(find.byTooltip(_en.storiesDeleteConfirm));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.storiesDeleteConfirm).last);
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('DELETE', '/home/stories/5'), hasLength(1));
      expect(find.text(_en.storiesDeleteDone), findsOneWidget);
      expect(find.text('Live one'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a refused delete shows the server message', (tester) async {
      replyMine([storyJson(5, 1, 'Me', mine: true, caption: 'Live one')]);
      kit.adapter.reply('DELETE', '/home/stories/5', 403, {
        'message': 'Not yours.',
      });
      await pumpPage(tester);
      await tester.tap(find.byTooltip(_en.storiesDeleteConfirm));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.storiesDeleteConfirm).last);
      await tester.pumpAndSettle();
      expect(find.text('Not yours.'), findsOneWidget);
      expect(find.text('Live one'), findsOneWidget);
      await settleToasts(tester);
    });
  });
}
