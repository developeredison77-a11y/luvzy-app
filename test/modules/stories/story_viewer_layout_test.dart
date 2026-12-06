// Story viewer on a 360x800 phone: no layout exception and
// no pause/play control (only the Pause button was removed).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_event.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/pages/story_viewer_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  final layoutErrors = <String>[];
  late void Function() restoreOnError;

  setUp(() {
    layoutErrors.clear();
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
  });
  tearDown(() async {
    AppToast.dismiss();
    await stories.dispose();
    await kit.dispose();
  });

  Future<void> open(WidgetTester tester, double textScale) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      if (details.exception.toString().contains('overflowed')) {
        layoutErrors.add(details.exceptionAsString());
        return;
      }
      original?.call(details);
    };
    restoreOnError = () => FlutterError.onError = original;
    addTearDown(restoreOnError);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (context, state) => const Text('home')),
        GoRoute(
          path: AppRoutes.storyViewer,
          builder: (context, state) => BlocProvider(
            create: (_) => stories.viewerBloc()..add(const ViewerStarted(11)),
            child: const StoryViewerPage(),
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
    unawaited(router.push(AppRoutes.storyViewerFor(11)));
    await tester.pump(const Duration(milliseconds: 400));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  // Text x2 guards the reaction row: six emoji slots must fit 360 px.
  for (final scale in [1.0, 2.0]) {
    testWidgets('360x800 text x$scale: no layout exception, no pause button', (
      tester,
    ) async {
      stories.replyStories();
      kit.adapter.reply('POST', '/home/stories/11/view', 200, {'viewed': true});
      await open(tester, scale);
      restoreOnError();
      expect(find.byType(StoryViewerPage), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(layoutErrors, isEmpty);
      expect(find.byIcon(Icons.pause), findsNothing);
      expect(find.byIcon(Icons.pause_rounded), findsNothing);
      expect(find.byIcon(Icons.play_arrow), findsNothing);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);
      expect(find.byTooltip('Pause'), findsNothing);
      expect(find.textContaining('Pause'), findsNothing);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
      expect(layoutErrors, isEmpty);
    });
  }
}
