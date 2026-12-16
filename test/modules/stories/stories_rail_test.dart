// Widget tests of the stories rail (the strip on the home page): tiles,
// states, own tile choices and paging.
import 'dart:async';
import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_rail.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/story_ring_tile.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/luvzy_tabs.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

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

  Future<GoRouter> pumpRail(
    WidgetTester tester, {
    StoriesRailLook look = StoriesRailLook.standard,
  }) => pumpRouted(
    tester,
    mediaAuth: stories.mediaAuth,
    initial: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: BlocProvider(
            create: (_) => stories.railBloc()..add(const StoriesRailStarted()),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: StoriesRail(ownName: 'Test User', look: look),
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

  testWidgets('Add story carries the plus badge in the standard look', (
    tester,
  ) async {
    stories.replyStories();
    await pumpRail(tester);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    expect(find.byType(LuvzyTabPill), findsNWidgets(2));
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
    // The real tiles with placeholder members, drawn as bones in a page
    // skeleton, as tall as the loaded rail's strip.
    expect(
      find.descendant(
        of: find.byType(StoriesRail),
        matching: find.byType(PageSkeleton),
      ),
      findsOneWidget,
    );
    expect(find.byType(StoryRingTile), findsWidgets);
    expect(
      tester.getSize(find.byType(StoryRingTile).first).width,
      StoryRingTile.width,
    );
    expect(find.text('Ana'), findsNothing);
    final loadingHeight = tester.getSize(find.byType(StoriesRail)).height;
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(PageSkeleton), findsNothing);
    expect(
      tester.getSize(find.byType(StoriesRail)).height,
      closeTo(loadingHeight, .5),
    );
    expect(find.text('Ana'), findsOneWidget);
  });

  for (final look in StoriesRailLook.values) {
    testWidgets('${look.name}: an own story counts, but not in Favourites', (
      tester,
    ) async {
      stories.replyStories(
        feed: [],
        mine: [storyJson(5, 1, 'Test User', mine: true)],
      );
      await pumpRail(tester, look: look);
      expect(find.text(_en.storiesTileYours), findsOneWidget);
      expect(find.text(_en.storiesSectionEmpty), findsNothing);
      expect(find.byType(ListView), findsOneWidget);

      await tester.tap(find.text(_en.storiesFilterFavourites));
      await tester.pumpAndSettle();
      expect(find.text(_en.storiesTileYours), findsNothing);
      expect(find.text(_en.storiesTileAdd), findsOneWidget);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
    });
  }

  for (final look in StoriesRailLook.values) {
    testWidgets('${look.name}: no Add story once the daily cap is used up', (
      tester,
    ) async {
      stories.replyStories(
        feed: [],
        mine: [storyJson(5, 1, 'Test User', mine: true)],
        settings: {'enabled': true, 'submissions_remaining_today': 0},
      );
      await pumpRail(tester, look: look);
      expect(find.text(_en.storiesTileAdd), findsNothing);
      expect(find.text(_en.storiesTileYours), findsOneWidget);

      // Favourites hides the own story too: nothing but the note is left.
      await tester.tap(find.text(_en.storiesFilterFavourites));
      await tester.pumpAndSettle();
      expect(find.byType(StoryRingTile), findsNothing);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Add story shows while at least one upload is left today', (
    tester,
  ) async {
    stories.replyStories(
      settings: {'enabled': true, 'submissions_remaining_today': 1},
    );
    await pumpRail(tester);
    expect(find.text(_en.storiesTileAdd), findsOneWidget);
  });

  testWidgets('says honestly when the community has no stories yet', (
    tester,
  ) async {
    stories.replyStories(feed: []);
    await pumpRail(tester);
    expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
    // The illustrated empty state, next to Add story.
    expect(find.byKey(const ValueKey('stories-empty')), findsOneWidget);
    expect(find.text(_en.storiesTileAdd), findsOneWidget);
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

    // The tab reads Favourites and still asks the server for filter=following.
    expect(_en.storiesFilterFavourites, 'Favourites');
    await tester.tap(find.text(_en.storiesFilterFavourites));
    await tester.pumpAndSettle();
    expect(
      kit.adapter
          .sent('GET', '/home/stories')
          .last
          .uri
          .queryParameters['filter'],
      'following',
    );
    expect(find.text('Ana'), findsNothing);
    expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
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

  testWidgets('with a live story: Add story adds, Your story plays it', (
    tester,
  ) async {
    stories.replyStories(
      mine: [
        storyJson(5, 1, 'Test User', mine: true),
        storyJson(4, 1, 'Test User', mine: true),
      ],
    );
    final router = await pumpRail(tester);
    // Facebook / Instagram: Add story first, then the member's own story.
    final add = tester.getCenter(find.text(_en.storiesTileAdd));
    final yours = tester.getCenter(find.text(_en.storiesTileYours));
    expect(add.dx, lessThan(yours.dx));

    await tester.tap(find.text(_en.storiesTileAdd));
    await tester.pumpAndSettle();
    expect(find.text('create page'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text(_en.storiesTileYours));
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

  testWidgets('a member with several stories: split ring, first unseen', (
    tester,
  ) async {
    stories.replyStories(
      feed: [
        storyJson(11, 9, 'Ana', viewed: true),
        storyJson(13, 9, 'Ana'),
        storyJson(15, 9, 'Ana'),
      ],
      mine: [
        storyJson(5, 1, 'Test User', mine: true),
        storyJson(4, 1, 'Test User', mine: true),
      ],
    );
    await pumpRail(tester);
    StoryRingTile tile(String label) => tester.widget<StoryRingTile>(
      find.ancestor(of: find.text(label), matching: find.byType(StoryRingTile)),
    );
    expect(tile('Ana').segments, 3);
    expect(tile(_en.storiesTileYours).segments, 2);
    expect(tile(_en.storiesTileAdd).segments, 1);
    expect(find.byKey(const ValueKey('story-ring-segments')), findsNWidgets(2));
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.text('viewer 13'), findsOneWidget);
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

  group('segmented look', () {
    testWidgets('empty feed shows the compact row with the add badge', (
      tester,
    ) async {
      stories.replyStories(feed: []);
      await pumpRail(tester, look: StoriesRailLook.segmented);
      expect(find.text(_en.storiesSectionTitle), findsOneWidget);
      expect(find.text(_en.storiesSectionSubtitle), findsOneWidget);
      expect(find.text(_en.storiesTileAdd), findsOneWidget);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
      expect(find.byType(ListView), findsNothing);
    });

    testWidgets('real stories still render as a ring list', (tester) async {
      stories.replyStories(feed: [storyJson(11, 9, 'Ana')]);
      await pumpRail(tester, look: StoriesRailLook.segmented);
      expect(find.byType(ListView), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text(_en.storiesSectionReviewNote), findsOneWidget);
      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();
      expect(find.text('viewer 11'), findsOneWidget);
    });

    testWidgets(
      'segments have 48px tap areas, equal heights, selected and switch the filter',
      (tester) async {
        stories.replyStories();
        kit.adapter.on('GET', '/home/stories', (request) async {
          final following =
              request.uri.queryParameters['filter'] == 'following';
          return FakeResponse.json(200, {
            'data': following ? <Object?>[] : [storyJson(11, 9, 'Ana')],
            'next_cursor': null,
          });
        });
        final handle = tester.ensureSemantics();
        await pumpRail(tester, look: StoriesRailLook.segmented);
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        double segmentHeight(String label) => tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .height;
        double tapHeight(String label) => tester
            .getSize(
              find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(InkWell),
                  )
                  .first,
            )
            .height;
        expect(tapHeight(_en.storiesFilterAll), greaterThanOrEqualTo(48));
        expect(
          tapHeight(_en.storiesFilterFavourites),
          greaterThanOrEqualTo(48),
        );
        expect(
          segmentHeight(_en.storiesFilterAll),
          segmentHeight(_en.storiesFilterFavourites),
        );
        expect(
          tester
              .getSemantics(find.text(_en.storiesFilterAll))
              .hasFlag(SemanticsFlag.isSelected),
          isTrue,
        );
        expect(
          tester
              .getSemantics(find.text(_en.storiesFilterFavourites))
              .hasFlag(SemanticsFlag.isSelected),
          isFalse,
        );

        await tester.tap(find.text(_en.storiesFilterFavourites));
        await tester.pumpAndSettle();
        expect(find.text('Ana'), findsNothing);
        expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
        expect(find.text(_en.storiesTileAdd), findsOneWidget);

        await tester.tap(find.text(_en.storiesFilterAll));
        await tester.pumpAndSettle();
        expect(find.text('Ana'), findsOneWidget);
        handle.dispose();
      },
    );

    testWidgets('no overflow at 320 wide and 2.0 text scale', (tester) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      stories.replyStories(feed: []);
      await pumpRail(tester, look: StoriesRailLook.segmented);
      expect(tester.takeException(), isNull);
      expect(find.text(_en.storiesSectionEmpty), findsOneWidget);
    });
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
