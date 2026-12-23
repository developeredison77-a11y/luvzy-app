// The stories module as the app wires it: rail on a home stub, the module's
// own routes and blocs from the service locator. Port of the old HomeScreen
// "opens a story, reacts and closes" scenario.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_rail.dart';
import 'package:luvzy_app/modules/stories/stories_module.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    sl
      ..registerSingleton<DioApiClient>(kit.api)
      ..registerSingleton<RealtimeHub>(kit.hub);
    const StoriesModule().register(sl);
  });
  tearDown(() async {
    AppToast.dismiss();
    await resetServiceLocator();
    await stories.dispose();
    await kit.dispose();
  });

  Future<GoRouter> pumpHome(WidgetTester tester) {
    useTallScreen(tester);
    return pumpRouted(
      tester,
      mediaAuth: stories.mediaAuth,
      initial: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: BlocProvider(
              create: (_) =>
                  sl<StoriesRailBloc>()..add(const StoriesRailStarted()),
              child: const SingleChildScrollView(
                child: StoriesRail(ownName: 'Test User'),
              ),
            ),
          ),
        ),
        ...const StoriesModule().routes(),
      ],
    );
  }

  /// The test client answers every image request with 400; the viewer
  /// shows its fallback, and Flutter also reports the failed load.
  void ignoreImageLoadErrors() {
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
  }

  /// A page push finishes over two frames; the story clock keeps frames
  /// coming, so these tests pump durations instead of settling.
  Future<void> pumpRoute(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  testWidgets('opens a story, reacts and closes', (tester) async {
    ignoreImageLoadErrors();
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('PUT', '/home/stories/11/reaction', 200, {
        'active': true,
        'reaction': '🔥',
        'reaction_count': 2,
      });
    await pumpHome(tester);
    expect(find.text('Ana'), findsOneWidget);

    await tester.tap(find.text('Ana'));
    await pumpRoute(tester);
    expect(find.textContaining('Ana · '), findsOneWidget);
    expect(find.byTooltip(_en.storiesViewerReportTooltip), findsOneWidget);
    expect(find.byTooltip(_en.storiesViewerCommentsTooltip), findsOneWidget);
    expect(kit.adapter.sent('POST', '/home/stories/11/view'), hasLength(1));

    await tester.tap(find.byTooltip(_en.storiesViewerReactOpen));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byTooltip(_en.storiesViewerReactTooltip('🔥')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(kit.adapter.sent('PUT', '/home/stories/11/reaction').single.json, {
      'reaction': '🔥',
      'active': true,
    });
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('story-react')),
        matching: find.text('🔥'),
      ),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip(_en.storiesViewerClose));
    await pumpRoute(tester);
    AppToast.dismiss();
    await tester.pump();
    expect(find.textContaining('Ana · '), findsNothing);
    // Back on the rail the seen story's ring is updated.
    expect(find.text('Ana'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('comments from the viewer: read, post and go back', (
    tester,
  ) async {
    ignoreImageLoadErrors();
    stories.replyStories();
    kit.adapter
      ..reply('POST', '/home/stories/11/view', 200, {'viewed': true})
      ..reply('GET', '/home/stories/11/comments', 200, {
        'data': {
          'data': [commentJson(5, 'Nice')],
          'current_page': 1,
          'last_page': 1,
        },
      })
      ..reply('POST', '/home/stories/11/comments', 201, {
        'data': commentJson(7, 'Lovely', mine: true),
      });
    final router = await pumpHome(tester);
    await tester.tap(find.text('Ana'));
    await pumpRoute(tester);
    await tester.tap(find.byTooltip(_en.storiesViewerCommentsTooltip));
    await pumpRoute(tester);
    expect(find.text(_en.storiesCommentsTitle), findsOneWidget);
    expect(find.text('Nice'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Lovely');
    await tester.tap(find.byTooltip(_en.storiesCommentsSend));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Lovely'), findsWidgets);
    expect(
      kit.adapter
          .sent('POST', '/home/stories/11/comments')
          .single
          .json['idempotency_key'],
      isNotNull,
    );

    router.pop();
    await pumpRoute(tester);
    // The viewer is back where the member left it.
    expect(find.textContaining('Ana · '), findsOneWidget);
    await tester.tap(find.byTooltip(_en.storiesViewerClose));
    await pumpRoute(tester);
    await tester.pumpAndSettle();
  });
}
