// Comments page: infinite scroll of comments and of each reply thread, with
// no "Load more" button, a skeleton footer and an inline retry.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/safety/domain/entities/member_report.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_bloc.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_event.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/pages/story_comments_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/field_error_finders.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late CommentsBloc bloc;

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

  Future<void> settle(WidgetTester tester) async {
    // The fake API answers on the real clock; the skeleton shimmer never
    // settles, so pump by hand.
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  final reports = <ReportTarget>[];
  setUp(reports.clear);

  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: BlocProvider<CommentsBloc>.value(
          value: bloc..add(const CommentsStarted(11)),
          child: StoryCommentsPage(
            reportSheet: (context, target) async {
              reports.add(target);
              return null;
            },
          ),
        ),
      ),
    );
    await settle(tester);
  }

  /// Comment pages of 20 (ids 100 down), [last] pages; page [slow] waits for
  /// [gate]; page [broken] fails while [fail] is set.
  List<int> serveComments(
    int last, {
    int slow = 0,
    Completer<void>? gate,
    int broken = 0,
    bool Function()? fail,
  }) {
    final asked = <int>[];
    kit.adapter.on('GET', '/home/stories/11/comments', (request) async {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      asked.add(page);
      if (page == slow && gate != null) await gate.future;
      if (page == broken && (fail?.call() ?? false)) {
        return FakeResponse.json(500, {'message': 'x'});
      }
      return FakeResponse.json(200, {
        'data': {
          'data': [
            for (var i = 0; i < 20; i++)
              commentJson(
                100 - (page - 1) * 20 - i,
                'c${100 - (page - 1) * 20 - i}',
              ),
          ],
          'current_page': page,
          'last_page': last,
        },
      });
    });
    return asked;
  }

  testWidgets('only someone else\'s comment can be reported', (tester) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(1, 'mine', mine: true), commentJson(2, 'theirs')],
        'current_page': 1,
        'last_page': 1,
      },
    });
    await show(tester);
    await tester.tap(find.byTooltip('Report'));
    await tester.pump();
    expect(reports.single.userId, 9);
    expect(reports.single.storyCommentId, 2);
    expect(reports.single.source, ReportSource.storyComment);
  });

  testWidgets('loads the next page near the bottom, one request at a time', (
    tester,
  ) async {
    useTallScreen(tester);
    final gate = Completer<void>();
    final asked = serveComments(3, slow: 2, gate: gate);
    await show(tester);
    expect(find.text('Load more comments'), findsNothing);
    // 20 rows of 56 px do not reach past the 1300 px view plus threshold, so
    // the second page is already asked for.
    expect(asked, [1, 2]);
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(asked, [1, 2]);
    expect(find.byType(PageSkeleton), findsOneWidget);
    gate.complete();
    await settle(tester);
    // 40 rows leave more than the threshold below, so page 3 waits for the
    // reader to scroll on.
    expect(asked, [1, 2]);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle(tester);
    expect(asked.toSet(), {1, 2, 3});
    expect(asked.where((p) => p == 2), hasLength(1));
    expect(asked.where((p) => p == 3), hasLength(1));
  });

  testWidgets('failure shows Try again inline and retry continues', (
    tester,
  ) async {
    useTallScreen(tester);
    var fail = true;
    final asked = serveComments(2, broken: 2, fail: () => fail);
    await show(tester);
    expect(asked, [1, 2]);
    fail = false;
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pump();
    expect(find.text(appText.discoveryListTryAgain), findsOneWidget);
    await tester.tap(find.text(appText.discoveryListTryAgain));
    await settle(tester);
    expect(find.text(appText.discoveryListTryAgain), findsNothing);
    expect(asked, [1, 2, 2]);
  });

  testWidgets('reply thread pages in when its end is reached', (tester) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice', replies: 30)],
        'current_page': 1,
        'last_page': 1,
      },
    });
    final asked = <int>[];
    kit.adapter.on('GET', '/home/stories/11/comments/5/replies', (request) {
      final page = int.parse(request.uri.queryParameters['page'] ?? '1');
      asked.add(page);
      return FakeResponse.json(200, {
        'data': {
          'data': [
            for (var i = 0; i < (page == 1 ? 20 : 10); i++)
              commentJson(1000 + page * 100 + i, 'r$page-$i', parent: 5),
          ],
          'current_page': page,
          'last_page': 2,
        },
      });
    });
    await show(tester);
    expect(asked, isEmpty);
    await tester.tap(find.text(appText.storiesCommentsViewReplies(30)));
    await settle(tester);
    expect(asked, [1]);
    await tester.drag(find.byType(ListView), const Offset(0, -1500));
    await settle(tester);
    expect(asked, [1, 2]);
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await settle(tester);
    expect(find.text('r2-9'), findsOneWidget);
  });

  testWidgets('a reply to an unopened thread shows, older replies join once', (
    tester,
  ) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice', replies: 1)],
        'current_page': 1,
        'last_page': 1,
      },
    });
    kit.adapter.reply('GET', '/home/stories/11/comments/5/replies', 200, {
      'data': {
        'data': [
          commentJson(6, 'Thanks', parent: 5),
          commentJson(8, 'Same!', parent: 5, mine: true),
        ],
        'current_page': 1,
        'last_page': 1,
      },
    });
    kit.adapter.reply('POST', '/home/stories/11/comments/5/replies', 201, {
      'data': commentJson(8, 'Same!', parent: 5, mine: true),
    });
    await show(tester);
    await tester.tap(find.text(appText.storiesCommentsReply));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Same!');
    await tester.tap(find.byTooltip(appText.storiesCommentsSend));
    await settle(tester);
    expect(find.text('Same!'), findsOneWidget);
    expect(find.text('Thanks'), findsOneWidget);
    expect(find.text(appText.storiesCommentsViewReplies(1)), findsNothing);
    expect(find.text(appText.storiesCommentsViewReplies(2)), findsNothing);
    expect(find.text('Reply posted.'), findsOneWidget);
  });

  testWidgets('posting a comment confirms it with a toast', (tester) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice')],
        'current_page': 1,
        'last_page': 1,
      },
    });
    kit.adapter.reply('POST', '/home/stories/11/comments', 201, {
      'data': commentJson(9, 'Great!', mine: true),
    });
    await show(tester);
    await tester.enterText(find.byType(TextField), 'Great!');
    await tester.tap(find.byTooltip(appText.storiesCommentsSend));
    await settle(tester);
    expect(find.text('Comment posted.'), findsOneWidget);
  });

  /// A phone-sized screen (360 x 800) with a [keyboard]-high keyboard open.
  void usePhoneWithKeyboard(WidgetTester tester, {double keyboard = 330}) {
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    tester.view.viewInsets = FakeViewPadding(bottom: keyboard * 2);
    addTearDown(tester.view.reset);
  }

  testWidgets('the keyboard open on a phone does not overflow the page', (
    tester,
  ) async {
    usePhoneWithKeyboard(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice')],
        'current_page': 1,
        'last_page': 1,
      },
    });
    await show(tester);
    await tester.showKeyboard(find.byType(TextField));
    await settle(tester);
    expect(tester.takeException(), isNull);
    // The field sits just above the keyboard, and the comment stays visible.
    final field = tester.getRect(find.byType(TextField));
    expect(field.bottom, lessThanOrEqualTo(800 - 330));
    expect(find.text('Nice').hitTestable(), findsOneWidget);
  });

  testWidgets('posting closes the keyboard and shows the new comment on top', (
    tester,
  ) async {
    usePhoneWithKeyboard(tester);
    serveComments(1);
    kit.adapter.reply('POST', '/home/stories/11/comments', 201, {
      'data': commentJson(900, 'Great!', mine: true),
    });
    await show(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await settle(tester);
    await tester.enterText(find.byType(TextField), 'Great!');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.byTooltip(appText.storiesCommentsSend));
    await settle(tester);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context?.widget,
      isNot(isA<EditableText>()),
    );
    expect(find.text('Great!').hitTestable(), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('a 422 on the comment shows under the field until edited', (
    tester,
  ) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Nice')],
        'current_page': 1,
        'last_page': 1,
      },
    });
    kit.adapter.reply('POST', '/home/stories/11/comments', 422, {
      'message': 'The given data was invalid.',
      'errors': {
        'body': ['The body field must not be greater than 240 characters.'],
      },
    });
    await show(tester);
    await tester.enterText(find.byType(TextField), 'Too long');
    await tester.tap(find.byTooltip(appText.storiesCommentsSend));
    await settle(tester);
    const message = 'The body field must not be greater than 240 characters.';
    // One match: under the field, not also as a toast.
    expect(find.text(message), findsOneWidget);
    expect(fieldErrorText(tester, find.byType(TextField)), message);

    await tester.enterText(find.byType(TextField), 'Shorter');
    await tester.pump();
    expect(find.text(message), findsNothing);
    expect(fieldErrorText(tester, find.byType(TextField)), isNull);
  });

  testWidgets('deleting a comment confirms it with a toast', (tester) async {
    useTallScreen(tester);
    kit.adapter.reply('GET', '/home/stories/11/comments', 200, {
      'data': {
        'data': [commentJson(5, 'Mine', mine: true)],
        'current_page': 1,
        'last_page': 1,
      },
    });
    kit.adapter.reply('DELETE', '/home/stories/11/comments/5', 200, {
      'data': {'deleted': true},
    });
    await show(tester);
    await tester.tap(find.byTooltip(appText.storiesCommentsDelete));
    await settle(tester);
    expect(find.text('Mine'), findsNothing);
    expect(find.text('Comment deleted.'), findsOneWidget);
  });
}
