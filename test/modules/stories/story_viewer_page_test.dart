// Viewer page: image stories, report feedback, and playback holds (app in
// the background, another route on top, sheets) plus a clean dispose.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_event.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/pages/story_viewer_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late GoRouter router;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
  });
  tearDown(() async {
    AppToast.dismiss();
    await stories.dispose();
    await kit.dispose();
  });

  /// Lets the fake API answer and the page react without running the story
  /// clock far.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  /// Shows a home stub and pushes the viewer on story [id] over it (the
  /// viewer closes back to the home stub). The story clock keeps frames
  /// coming, so these tests pump explicit durations.
  Future<void> openViewer(WidgetTester tester, {int id = 11}) async {
    useTallScreen(tester);
    // The test client answers every image request with 400; the viewer
    // shows its fallback, and Flutter also reports the failed load.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Text('home')),
        GoRoute(
          path: '/cover',
          builder: (context, state) => const Scaffold(body: Text('cover')),
        ),
        GoRoute(
          path: AppRoutes.memberProfileFull,
          builder: (context, state) => Scaffold(
            body: Text('profile ${state.pathParameters[AppRoutes.idParam]}'),
          ),
        ),
        GoRoute(
          path: AppRoutes.storyComments,
          builder: (context, state) =>
              const Scaffold(body: Text('comments page')),
        ),
        GoRoute(
          path: AppRoutes.storyViewer,
          builder: (context, state) => BlocProvider(
            create: (_) => stories.viewerBloc()..add(ViewerStarted(id)),
            child: StoryViewerPage(viewersBloc: stories.viewersBloc),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<MediaAuth>.value(
        value: stories.mediaAuth,
        child: MaterialApp.router(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    unawaitedPush(router, AppRoutes.storyViewerFor(id));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }

  double? progress(WidgetTester tester) => tester
      .widget<LinearProgressIndicator>(
        find.byType(LinearProgressIndicator, skipOffstage: false),
      )
      .value;

  /// Closes the viewer so no story clock is left running.
  Future<void> closeViewer(WidgetTester tester) async {
    await tester.tap(find.byTooltip(_en.storiesViewerClose));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows the story, marks it seen and offers report and comments', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    expect(find.textContaining('Ana'), findsOneWidget);
    // No description over the story, as in Facebook stories.
    expect(find.text('Golden hour'), findsNothing);
    expect(find.byTooltip(_en.storiesViewerMoreTooltip), findsOneWidget);
    expect(find.byTooltip(_en.storiesViewerCommentsTooltip), findsOneWidget);
    expect(kit.adapter.sent('POST', '/home/stories/11/view'), hasLength(1));
    await closeViewer(tester);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('stories switched off while open: toast and close on resume', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    expect(find.byTooltip(_en.storiesViewerClose), findsOneWidget);
    stories.replyStories(
      settings: const {'enabled': false, 'comments_enabled': true},
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(_en.storiesTurnedOff), findsOneWidget);
    expect(find.text('home'), findsOneWidget);
    expect(find.byTooltip(_en.storiesViewerClose), findsNothing);
    AppToast.dismiss();
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('several own stories: one bar each, a tap plays the next', (
    tester,
  ) async {
    stories.replyStories(
      mine: [
        storyJson(5, 1, 'Test', mine: true, caption: 'Second'),
        storyJson(4, 1, 'Test', mine: true, caption: 'First'),
      ],
    );
    await openViewer(tester, id: 4);
    Finder position(int index) => find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          w.properties.label == _en.storiesViewerPosition(index, 2),
    );
    double? bar(int i) => tester
        .widget<LinearProgressIndicator>(find.byKey(ValueKey('story-bar-$i')))
        .value;
    expect(find.text('First'), findsNothing);
    expect(bar(0), greaterThan(0));
    expect(bar(1), 0);
    expect(position(1), findsOne);

    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width * .8, size.height / 2));
    await settle(tester);
    expect(find.text('Second'), findsNothing);
    expect(bar(0), 1);
    expect(bar(1), lessThan(1));
    expect(position(2), findsOne);
    await closeViewer(tester);
  });

  testWidgets('the viewer has no share option', (tester) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    expect(find.byIcon(Icons.share_outlined), findsNothing);
    expect(find.byIcon(Icons.share), findsNothing);
    await closeViewer(tester);
  });

  testWidgets('opens a story, reacts and closes', (tester) async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('PUT', '/home/stories/11/reaction', 200, {
        'active': true,
        'reaction': '🔥',
        'reaction_count': 2,
      });
    await openViewer(tester);
    // Reels layout: one React button in the right-hand rail opens the strip.
    expect(find.byTooltip(_en.storiesViewerReactTooltip('🔥')), findsNothing);
    await tester.tap(find.byTooltip(_en.storiesViewerReactOpen));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip(_en.storiesViewerReactTooltip('🔥')));
    await settle(tester);
    expect(kit.adapter.sent('PUT', '/home/stories/11/reaction').single.json, {
      'reaction': '🔥',
      'active': true,
    });
    // The strip closes; the rail shows the chosen reaction and the count.
    expect(find.byTooltip(_en.storiesViewerReactTooltip('🔥')), findsNothing);
    final react = find.byKey(const ValueKey('story-react'));
    expect(
      find.descendant(of: react, matching: find.text('🔥')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: react, matching: find.text('2')),
      findsOneWidget,
    );
    expect(find.text(_en.storiesViewerReactionSent), findsOneWidget);
    await closeViewer(tester);
    AppToast.dismiss();
    await tester.pump();
    expect(find.textContaining('Ana'), findsNothing);
  });

  Future<void> reportAs(WidgetTester tester, String option) async {
    await tester.tap(find.byKey(const ValueKey('story-viewer-menu')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(_en.storiesReportMenuItem));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(option));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }

  testWidgets('a report shows the server message', (tester) async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/11/reports', 201, {
        'message': 'Thanks, we will look.',
        'duplicate': false,
      });
    await openViewer(tester);
    await reportAs(tester, _en.storiesReportSpam);
    expect(find.text('Thanks, we will look.'), findsOneWidget);
    expect(kit.adapter.sent('POST', '/home/stories/11/reports').single.json, {
      'category': 'spam',
    });
    await closeViewer(tester);
  });

  testWidgets('a report without a message falls back to the app copy', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/11/reports', 201, {'duplicate': false});
    await openViewer(tester);
    await reportAs(tester, _en.storiesReportNudity);
    expect(find.text(_en.storiesReportSent), findsOneWidget);
    await closeViewer(tester);
  });

  testWidgets('a repeated report says it was already reported', (tester) async {
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('POST', '/home/stories/11/reports', 200, {'duplicate': true});
    await openViewer(tester);
    await reportAs(tester, _en.storiesReportHarassment);
    expect(find.text(_en.storiesReportDuplicate), findsOneWidget);
    await closeViewer(tester);
  });

  testWidgets('the story clock holds while the report sheet is open', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.tap(find.byTooltip(_en.storiesViewerMoreTooltip));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    final resumed = progress(tester)!;
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(resumed));
    await closeViewer(tester);
  });

  testWidgets(
    'the reaction strip holds the clock; a tap outside closes it unsent',
    (tester) async {
      stories.replyStories();
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await openViewer(tester);
      await tester.tap(find.byTooltip(_en.storiesViewerReactOpen));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byTooltip(_en.storiesViewerReactTooltip('❤️')),
        findsOneWidget,
      );
      final held = progress(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(progress(tester), held);
      await tester.tapAt(const Offset(40, 400));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byTooltip(_en.storiesViewerReactTooltip('❤️')), findsNothing);
      expect(kit.adapter.sent('PUT', '/home/stories/11/reaction'), isEmpty);
      final resumed = progress(tester)!;
      await tester.pump(const Duration(seconds: 1));
      expect(progress(tester)!, greaterThan(resumed));
      await closeViewer(tester);
    },
  );

  testWidgets('the viewer has no pause control, only close', (tester) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    expect(find.byTooltip('Pause'), findsNothing);
    expect(find.byTooltip('Resume'), findsNothing);
    expect(find.byIcon(Icons.pause), findsNothing);
    expect(find.byIcon(Icons.play_arrow), findsNothing);
    expect(find.byTooltip(_en.storiesViewerClose), findsOneWidget);
    await closeViewer(tester);
  });

  testWidgets('pressing and holding the story holds the clock', (tester) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.pump(const Duration(seconds: 1));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(Scaffold).last),
    );
    await tester.pump(const Duration(milliseconds: 700));
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(held!));
    await closeViewer(tester);
  });

  testWidgets('the story clock stops in the background and resumes', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.pump(const Duration(seconds: 1));
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
      final held = progress(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(progress(tester), held, reason: '$state holds the story clock');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(progress(tester)!, greaterThan(held!));
    }
    await closeViewer(tester);
  });

  testWidgets('another route on top holds the story clock until it closes', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.pump(const Duration(seconds: 1));
    unawaitedPush(router, '/cover');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('cover'), findsOneWidget);
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);

    router.pop();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(held!));
    await closeViewer(tester);
  });

  testWidgets('comments open over the viewer and hold it', (tester) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.tap(find.byTooltip(_en.storiesViewerCommentsTooltip));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('comments page'), findsOneWidget);
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);
    router.pop();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(held!));
    await closeViewer(tester);
  });

  testWidgets(
    'the clock runs to the end of the story and closes after the last one',
    (tester) async {
      stories.replyStories();
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await openViewer(tester);
      await tester.pump(const Duration(seconds: 8));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('home'), findsOneWidget);
      expect(find.byType(StoryViewerPage), findsNothing);
    },
  );

  testWidgets('leaving the page cancels its clock without errors', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await closeViewer(tester);
    // Time keeps passing after the page is gone: no clock fires into a
    // disposed page and no timer is left pending at the end of the test.
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(StoryViewerPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a story that is gone says stories are not available', (
    tester,
  ) async {
    stories.replyStories();
    await openViewer(tester, id: 999);
    expect(find.text(_en.storiesAddUnavailable), findsOneWidget);
  });

  testWidgets('a failed load shows the reason with Retry', (tester) async {
    stories.replyStories();
    kit.adapter
      ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
      ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
    await openViewer(tester);
    expect(find.text('Boom.'), findsOneWidget);
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await tester.tap(find.text(_en.commonActionRetry));
    await settle(tester);
    expect(find.textContaining('Ana'), findsOneWidget);
    await closeViewer(tester);
  });

  testWidgets(
    'own stories show stats and delete, without report or reactions',
    (tester) async {
      stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
      await openViewer(tester, id: 4);
      // Counts sit in the right-hand rail: 3 views, 1 reaction, 2 comments.
      Finder inRail(String key, String text) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.text(text),
      );
      expect(inRail('story-views', '3'), findsOneWidget);
      expect(inRail('story-reactions', '1'), findsOneWidget);
      expect(inRail('story-comments', '2'), findsOneWidget);
      expect(find.byKey(const ValueKey('story-viewer-menu')), findsNothing);
      expect(find.byTooltip(_en.storiesViewerReactOpen), findsNothing);
      expect(find.byTooltip(_en.storiesViewerReactTooltip('🔥')), findsNothing);
      // Delete is in the "more" menu of the rail, not a separate button.
      expect(find.text(_en.storiesDeleteMenuItem), findsNothing);
      await tester.tap(find.byTooltip(_en.storiesViewerMoreTooltip));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_en.storiesDeleteMenuItem), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 400));
      await closeViewer(tester);
    },
  );

  testWidgets('the owner can open the comments of her live story', (
    tester,
  ) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    await openViewer(tester, id: 4);
    expect(find.byTooltip(_en.storiesViewerCommentsTooltip), findsOneWidget);
    expect(find.byTooltip(_en.storiesViewerReactTooltip('🔥')), findsNothing);
    await closeViewer(tester);
  });

  testWidgets('a pending own story has no comments button', (tester) async {
    stories.replyStories(
      feed: [],
      mine: [storyJson(4, 1, 'Me', mine: true, status: 'pending')],
    );
    await openViewer(tester, id: 4);
    expect(find.byTooltip(_en.storiesViewerCommentsTooltip), findsNothing);
    await closeViewer(tester);
  });

  testWidgets('deleting two own stories in one session clears the busy state', (
    tester,
  ) async {
    stories.replyStories(
      feed: [],
      mine: [
        storyJson(4, 1, 'Me', mine: true),
        storyJson(5, 1, 'Me', mine: true),
      ],
    );
    kit.adapter
      ..reply('DELETE', '/home/stories/4', 200, {'message': 'ok'})
      ..reply('DELETE', '/home/stories/5', 200, {'message': 'ok'});
    await openViewer(tester, id: 4);
    final menu = find.byKey(const ValueKey('story-more-menu'));
    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(GradientButton),
    );
    Future<void> deleteShown() async {
      await tester.tap(find.byTooltip(_en.storiesViewerMoreTooltip));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(_en.storiesDeleteMenuItem));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(confirm);
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 300));
    }

    await deleteShown();
    expect(kit.adapter.sent('DELETE', '/home/stories/4'), hasLength(1));
    // The next own story is shown with a usable "more" menu (no spinner).
    expect(menu, findsOneWidget);
    await deleteShown();
    expect(kit.adapter.sent('DELETE', '/home/stories/5'), hasLength(1));
    await tester.pump(const Duration(milliseconds: 400));
  });

  Future<void> openViewersSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('story-views')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
  }

  testWidgets('the eye of an own story opens the viewers sheet', (
    tester,
  ) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    kit.adapter.reply(
      'GET',
      '/home/stories/4/viewers',
      200,
      viewersPageJson([
        viewerJson(2, 'Aman', reaction: '🔥', photo: 'https://x.test/p.jpg'),
        viewerJson(1, 'Bela'),
      ], total: 2),
    );
    await openViewer(tester, id: 4);
    await openViewersSheet(tester);
    expect(kit.adapter.sent('GET', '/home/stories/4/viewers'), hasLength(1));
    expect(find.text(_en.storiesViewersTitle), findsOneWidget);
    // The sheet shows the endpoint's total, the rail the story's count (3).
    expect(find.text('2 viewers'), findsOneWidget);
    expect(find.text('Aman'), findsOneWidget);
    expect(find.text('Bela'), findsOneWidget);
    expect(find.text('🔥'), findsOneWidget);
    // A photo that fails to load (or none) shows the initial, no toast.
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    await closeViewer(tester);
  });

  testWidgets('the viewers sheet says when nobody viewed yet', (tester) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    kit.adapter.reply(
      'GET',
      '/home/stories/4/viewers',
      200,
      viewersPageJson([]),
    );
    await openViewer(tester, id: 4);
    await openViewersSheet(tester);
    expect(find.text(_en.storiesViewersEmpty), findsOneWidget);
    expect(find.text('0 viewers'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    await closeViewer(tester);
  });

  // The viewer never shows removed stories (the own group keeps approved and
  // pending ones), so the inert eye for `removed` cannot be reached from the
  // page; a pending story, which the server answers with an empty list, keeps
  // a working eye.
  testWidgets('a pending own story keeps a working eye with an empty list', (
    tester,
  ) async {
    stories.replyStories(
      feed: [],
      mine: [storyJson(4, 1, 'Me', mine: true, status: 'pending')],
    );
    kit.adapter.reply(
      'GET',
      '/home/stories/4/viewers',
      200,
      viewersPageJson([]),
    );
    await openViewer(tester, id: 4);
    final views = find.byKey(const ValueKey('story-views'));
    expect(
      find.descendant(of: views, matching: find.text('3')),
      findsOneWidget,
    );
    await openViewersSheet(tester);
    expect(find.text(_en.storiesViewersEmpty), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    await closeViewer(tester);
  });

  testWidgets('the author line of someone else\'s story opens the profile', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.tap(find.textContaining('Ana'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('profile 9'), findsOneWidget);
    // The story is held while the profile is open, and Back returns to it.
    router.pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('profile 9'), findsNothing);
    expect(find.textContaining('Ana'), findsOneWidget);
    await closeViewer(tester);
  });

  testWidgets('the member\'s own author line does not open a profile', (
    tester,
  ) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    await openViewer(tester, id: 4);
    await tester.tap(find.byType(MemberAvatar));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('profile'), findsNothing);
    await closeViewer(tester);
  });

  testWidgets('a viewer row opens that member\'s profile on top of the sheet', (
    tester,
  ) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    kit.adapter.reply(
      'GET',
      '/home/stories/4/viewers',
      200,
      viewersPageJson([viewerJson(2, 'Aman')]),
    );
    await openViewer(tester, id: 4);
    await openViewersSheet(tester);
    await tester.tap(find.text('Aman'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    // viewerJson gives member id 100 + row id.
    expect(find.text('profile 102'), findsOneWidget);
    router.pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    // Back returns to the sheet.
    expect(find.text('Aman'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    await closeViewer(tester);
  });

  testWidgets('the story clock holds while the viewers sheet is open', (
    tester,
  ) async {
    stories.replyStories(feed: [], mine: [storyJson(4, 1, 'Me', mine: true)]);
    kit.adapter.reply(
      'GET',
      '/home/stories/4/viewers',
      200,
      viewersPageJson([viewerJson(2, 'Aman')]),
    );
    await openViewer(tester, id: 4);
    await openViewersSheet(tester);
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    final resumed = progress(tester)!;
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(resumed));
    await closeViewer(tester);
  });

  testWidgets('the story clock holds while a profile is open on top', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
    await openViewer(tester);
    await tester.tap(find.textContaining('Ana'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('profile 9'), findsOneWidget);
    final held = progress(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester), held);
    router.pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    final resumed = progress(tester)!;
    await tester.pump(const Duration(seconds: 1));
    expect(progress(tester)!, greaterThan(resumed));
    await closeViewer(tester);
  });
}

/// Pushes [location] without waiting for the page to be popped.
void unawaitedPush(GoRouter router, String location) {
  // ignore: discarded_futures
  router.push<void>(location);
}
