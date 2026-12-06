// Widget tests of the stories rail (the strip on the home page): tiles,
// states, own tile choices and paging.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_rail.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/core/fake_http_adapter.dart';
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

  Future<GoRouter> pumpRail(WidgetTester tester) => pumpRouted(
    tester,
    mediaAuth: stories.mediaAuth,
    initial: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: BlocProvider(
            create: (_) => stories.railBloc()..add(const StoriesRailStarted()),
            child: const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: StoriesRail(ownName: 'Test User'),
            ),
          ),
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

  testWidgets('shows the intro, own add tile, members and the review note', (
    tester,
  ) async {
    stories.replyStories(
      feed: [storyJson(11, 9, 'Ana'), storyJson(12, 8, 'Mira', viewed: true)],
    );
    await pumpRail(tester);
    expect(find.text(_en.storiesSectionTitle), findsOneWidget);
    expect(find.text(_en.storiesSectionSubtitle), findsOneWidget);
    expect(find.text(_en.storiesTileAdd), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Mira'), findsOneWidget);
    expect(find.text(_en.storiesSectionReviewNote), findsOneWidget);
  });

  testWidgets('shows a skeleton while loading, then the rail', (tester) async {
    final gate = Completer<void>();
    stories.replyStories();
    kit.adapter.on('GET', '/home/stories', (_) async {
      await gate.future;
      return FakeResponse.json(200, {
        'data': [storyJson(11, 9, 'Ana')],
        'next_cursor': null,
      });
    });
    await pumpRail(tester);
    expect(find.byType(LoadingSkeleton), findsOneWidget);
    expect(find.text('Ana'), findsNothing);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(LoadingSkeleton), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
  });

  testWidgets('says honestly when the community has no stories yet', (
    tester,
  ) async {
    stories.replyStories(feed: []);
    await pumpRail(tester);
    expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
  });

  testWidgets('the chips switch the feed filter and show its empty text', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.on('GET', '/home/stories', (request) async {
      final following = request.uri.queryParameters['filter'] == 'following';
      return FakeResponse.json(200, {
        'data': following ? <Object?>[] : [storyJson(11, 9, 'Ana')],
        'next_cursor': null,
      });
    });
    await pumpRail(tester);
    expect(find.text(_en.storiesFilterAll), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);

    await tester.tap(find.text(_en.storiesFilterFollowing));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsNothing);
    expect(find.text(_en.storiesSectionEmptyFollowing), findsOneWidget);
    expect(find.text(_en.storiesTileAdd), findsOneWidget);

    await tester.tap(find.text(_en.storiesFilterAll));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text(_en.storiesSectionEmpty), findsNothing);
  });

  testWidgets('a refused feed explains how to complete the profile', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter.reply('GET', '/home/stories', 403, {'message': 'Refused.'});
    await pumpRail(tester);
    expect(find.text(_en.storiesSectionProfileIncomplete), findsOneWidget);
    expect(find.text(_en.storiesTileAdd), findsOneWidget);
  });

  testWidgets('shows the server message with Retry when everything fails', (
    tester,
  ) async {
    stories.replyStories();
    kit.adapter
      ..reply('GET', '/home/stories', 500, {'message': 'Boom.'})
      ..reply('GET', '/home/stories/mine', 500, {'message': 'Boom.'});
    await pumpRail(tester);
    expect(find.text(_en.storiesSectionUnavailableTitle), findsOneWidget);
    expect(find.text('Boom.'), findsOneWidget);

    stories.replyStories();
    await tester.tap(find.text(_en.commonActionRetry));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text(_en.storiesSectionUnavailableTitle), findsNothing);
  });

  testWidgets('the own tile opens the create page when no story is live', (
    tester,
  ) async {
    stories.replyStories();
    await pumpRail(tester);
    await tester.tap(find.text(_en.storiesTileAdd));
    await tester.pumpAndSettle();
    expect(find.text('create page'), findsOneWidget);
  });

  testWidgets('the own tile with a live story offers view or add another', (
    tester,
  ) async {
    stories.replyStories(
      mine: [
        storyJson(5, 1, 'Test User', mine: true),
        storyJson(4, 1, 'Test User', mine: true),
      ],
    );
    final router = await pumpRail(tester);
    expect(find.text(_en.storiesTileYours), findsOneWidget);

    await tester.tap(find.text(_en.storiesTileYours));
    await tester.pumpAndSettle();
    expect(find.text(_en.storiesOwnView), findsOneWidget);
    await tester.tap(find.text(_en.storiesOwnAddAnother));
    await tester.pumpAndSettle();
    expect(find.text('create page'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text(_en.storiesTileYours));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_en.storiesOwnView));
    await tester.pumpAndSettle();
    // Played oldest first: the viewer opens on the oldest live story.
    expect(find.text('viewer 4'), findsOneWidget);
  });

  testWidgets('the own tile says so when stories are switched off', (
    tester,
  ) async {
    stories.replyStories(settings: {'enabled': false});
    await pumpRail(tester);
    await tester.tap(find.text(_en.storiesTileAdd));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(_en.storiesAddUnavailable), findsOneWidget);
    expect(find.text('create page'), findsNothing);
    await settleToasts(tester);
  });

  testWidgets('a member tile opens the viewer on their first story', (
    tester,
  ) async {
    stories.replyStories(
      feed: [storyJson(11, 9, 'Ana'), storyJson(13, 9, 'Ana')],
    );
    await pumpRail(tester);
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.text('viewer 11'), findsOneWidget);
  });

  testWidgets('scrolling near the end loads the next page', (tester) async {
    kit.adapter
      ..reply('GET', '/home/stories/settings', 200, {'enabled': true})
      ..reply('GET', '/home/stories/mine', 200, {'data': []})
      ..on('GET', '/home/stories', (request) {
        final cursor = request.uri.queryParameters['cursor'];
        return FakeResponse.json(200, {
          'data': cursor == null
              ? [for (var i = 1; i <= 14; i++) storyJson(i, 100 + i, 'M$i')]
              : [storyJson(50, 150, 'Late')],
          'next_cursor': cursor == null ? 'c1' : null,
        });
      });
    await pumpRail(tester);
    expect(find.text('Late'), findsNothing);
    final before = kit.adapter.sent('GET', '/home/stories').length;
    expect(before, 1);
    await tester.drag(find.byType(ListView), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(kit.adapter.sent('GET', '/home/stories'), hasLength(2));
    expect(
      kit.adapter.sent('GET', '/home/stories').last.uri.queryParameters,
      containsPair('cursor', 'c1'),
    );
    await tester.drag(find.byType(ListView), const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(find.text('Late'), findsOneWidget);
  });
}
