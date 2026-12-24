// Comments: a commenter's avatar and name open that member's profile, the
// member's own comment does not, and the avatar shows the author's photo.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_bloc.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_event.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/pages/story_comments_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late CommentsBloc bloc;
  late GoRouter router;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit);
    bloc = stories.commentsBloc();
  });
  tearDown(() async {
    AppToast.dismiss();
    await bloc.close();
    await stories.dispose();
    await kit.dispose();
  });

  Future<void> show(WidgetTester tester) async {
    useTallScreen(tester);
    // The test client answers every image request with 400; the avatar
    // shows its initial, and Flutter also reports the failed load.
    final original = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      original?.call(details);
    };
    addTearDown(() => FlutterError.onError = original);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [
          commentJson(5, 'Nice', photo: 'https://x.test/ana.jpg'),
          commentJson(6, 'Mine', mine: true),
        ],
        'current_page': 1,
        'last_page': 1,
      },
    });
    router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => BlocProvider<CommentsBloc>.value(
            value: bloc..add(const CommentsStarted(11)),
            child: const StoryCommentsPage(),
          ),
        ),
        GoRoute(
          path: AppRoutes.memberProfileFull,
          builder: (context, state) => Scaffold(
            body: Text('profile ${state.pathParameters[AppRoutes.idParam]}'),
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
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('the comment avatar carries the author photo', (tester) async {
    await show(tester);
    final avatars = tester.widgetList<MemberAvatar>(find.byType(MemberAvatar));
    expect(
      avatars.map((a) => a.photoUrl),
      containsAll(<String?>['https://x.test/ana.jpg', null]),
    );
  });

  testWidgets('tapping the commenter\'s avatar opens the profile', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.byType(MemberAvatar).first);
    await settle(tester);
    expect(find.text('profile 9'), findsOneWidget);
  });

  testWidgets('tapping the commenter\'s name opens the profile', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.textContaining('Ana · '));
    await settle(tester);
    expect(find.text('profile 9'), findsOneWidget);
  });

  testWidgets('the member\'s own comment does not open a profile', (
    tester,
  ) async {
    await show(tester);
    await tester.tap(find.textContaining('Test · '));
    await settle(tester);
    await tester.tap(find.byType(MemberAvatar).last);
    await settle(tester);
    expect(find.textContaining('profile'), findsNothing);
  });
}
