// Share a story: what the server allows, choosing and checking a file,
// upload with retry, and the page that drives it.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_bloc.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_event.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_state.dart';
import 'package:luvzy_app/modules/stories/create/presentation/pages/create_story_page.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_activity.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_check.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_file.dart';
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

  StoryMediaFile mediaFile(
    String name,
    List<int> bytes, {
    StoryMedia kind = StoryMedia.image,
  }) {
    final dir = Directory.systemTemp.createTempSync('luvzy_create');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows keeps an uploaded file open a little longer.
      }
    });
    final file = File('${dir.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(bytes);
    return StoryMediaFile(
      path: file.path,
      filename: name,
      kind: kind,
      sizeBytes: bytes.length,
    );
  }

  group('bloc', () {
    late CreateStoryBloc bloc;
    late FakeStoryMediaPicker picker;

    setUp(() {
      picker = FakeStoryMediaPicker();
      bloc = stories.createBloc(picker);
    });
    tearDown(() => bloc.close());

    Future<CreateStoryState> after(
      CreateStoryEvent event,
      bool Function(CreateStoryState) test,
    ) {
      final next = bloc.stream.firstWhere(test);
      bloc.add(event);
      return next;
    }

    test('opens the form when stories are usable', () async {
      stories.replyStories();
      final form =
          await after(const CreateStoryStarted(), (s) => s is CreateStoryForm)
              as CreateStoryForm;
      expect(form.canSubmit, isFalse);
      expect(form.media, isNull);
    });

    test('says why the member cannot share', () async {
      stories.replyStories(settings: {'enabled': false});
      var state =
          await after(
                const CreateStoryStarted(),
                (s) => s is CreateStoryUnavailable,
              )
              as CreateStoryUnavailable;
      expect(state.reason, StoryUnavailableReason.disabled);

      stories.replyStories(settings: {'enabled': true, 'eligible': false});
      state =
          await after(
                const CreateStoryRetried(),
                (s) => s is CreateStoryUnavailable,
              )
              as CreateStoryUnavailable;
      expect(state.reason, StoryUnavailableReason.notEligible);
    });

    test('a failed settings load can retry', () async {
      kit.adapter.reply('GET', '/home/stories/settings', 500, {
        'message': 'Boom.',
      });
      final failed =
          await after(
                const CreateStoryStarted(),
                (s) => s is CreateStoryFailure,
              )
              as CreateStoryFailure;
      expect(failed.failure.serverMessage, 'Boom.');
      stories.replyStories();
      expect(
        await after(const CreateStoryRetried(), (s) => s is CreateStoryForm),
        isA<CreateStoryForm>(),
      );
    });

    test('a file over the server limit is refused with the reason', () async {
      stories.replyStories(settings: {'enabled': true, 'max_image_bytes': 2});
      await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
      picker.file = mediaFile('big.jpg', [1, 2, 3]);
      final form =
          await after(
                const StoryMediaPickRequested(StoryMediaKind.photo),
                (s) =>
                    s is CreateStoryForm &&
                    s.phase == CreateStoryPhase.idle &&
                    s.issue != null,
              )
              as CreateStoryForm;
      expect(form.issue!.problem, StoryMediaProblem.imageTooLarge);
      expect(form.media, isNull);
      expect(picker.asked, [StoryMediaKind.photo]);
    });

    test('backing out of the picker changes nothing', () async {
      stories.replyStories();
      await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
      picker.file = null;
      final form =
          await after(
                const StoryMediaPickRequested(StoryMediaKind.video),
                (s) => s is CreateStoryForm && s.phase == CreateStoryPhase.idle,
              )
              as CreateStoryForm;
      expect(form.media, isNull);
      expect(form.issue, isNull);
    });

    test(
      'uploads with the caption, reports it and keeps the file on failure',
      () async {
        stories.replyStories();
        await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
        picker.file = mediaFile('moment.jpg', [1, 2, 3, 4]);
        await after(
          const StoryMediaPickRequested(StoryMediaKind.photo),
          (s) => s is CreateStoryForm && s.media != null,
        );

        kit.adapter.reply('POST', '/home/stories', 500, {'message': 'Boom.'});
        final failed =
            await after(
                  const StorySubmitted('Sunset'),
                  (s) => s is CreateStoryForm && s.failure != null,
                )
                as CreateStoryForm;
        expect(failed.media, isNotNull);
        expect(failed.canSubmit, isTrue);

        kit.adapter.reply('POST', '/home/stories', 201, {
          'data': storyJson(40, 1, 'Me', mine: true, status: 'pending'),
          'moderation_status': 'pending',
        });
        final published = stories.repository.watchActivity().first;
        final done =
            await after(
                  const StorySubmitted('Sunset'),
                  (s) => s is CreateStoryPublished,
                )
                as CreateStoryPublished;
        expect(done.result.pendingReview, isTrue);
        expect(await published, const StoryPublished(40));
        expect(
          kit.adapter
              .sent('POST', '/home/stories')
              .last
              .form!
              .fields
              .single
              .value,
          'Sunset',
        );
      },
    );

    test('sharing is ignored while nothing is chosen', () async {
      stories.replyStories();
      await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
      bloc.add(const StorySubmitted('x'));
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('POST', '/home/stories'), isEmpty);
    });
  });

  group('page', () {
    Future<void> pumpPage(
      WidgetTester tester,
      FakeStoryMediaPicker picker,
    ) async {
      useTallScreen(tester);
      await pumpRouted(
        tester,
        mediaAuth: stories.mediaAuth,
        initial: '/home',
        routes: [
          stubRoute('/home', 'home'),
          GoRoute(
            path: '/create',
            builder: (context, state) => BlocProvider(
              create: (_) =>
                  stories.createBloc(picker)..add(const CreateStoryStarted()),
              child: const CreateStoryPage(),
            ),
          ),
        ],
      ).then((router) async {
        // ignore: discarded_futures
        router.push<void>('/create');
        await tester.pumpAndSettle();
      });
    }

    testWidgets('shares a photo with a caption and closes with a toast', (
      tester,
    ) async {
      stories.replyStories();
      final picker = FakeStoryMediaPicker(
        mediaFile('moment.jpg', [1, 2, 3, 4]),
      );
      kit.adapter.reply('POST', '/home/stories', 201, {
        'data': storyJson(40, 1, 'Me', mine: true),
        'moderation_status': 'approved',
      });
      await pumpPage(tester, picker);
      expect(find.text(_en.storiesAddCaptionTitle), findsOneWidget);
      await tester.tap(find.text(_en.storiesAddChoosePhoto));
      await tester.pumpAndSettle();
      expect(find.text('moment.jpg'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Sunset');
      await tester.tap(find.text(_en.storiesAddShare));
      await tester.pump();
      // The file is read from disk on the real clock (when the multipart
      // body is built and again when it is sent): alternate real time and
      // frames until the upload has finished, bounded.
      for (
        var i = 0;
        i < 100 && find.text(_en.storiesAddLive).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pumpAndSettle();
      expect(find.text(_en.storiesAddLive), findsOneWidget);
      expect(find.text('home'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('says stories are not available when switched off', (
      tester,
    ) async {
      stories.replyStories(settings: {'enabled': false});
      await pumpPage(tester, FakeStoryMediaPicker());
      expect(find.text(_en.storiesAddUnavailable), findsOneWidget);
    });

    testWidgets('shows a too-large photo message', (tester) async {
      stories.replyStories(settings: {'enabled': true, 'max_image_bytes': 2});
      await pumpPage(
        tester,
        FakeStoryMediaPicker(mediaFile('big.jpg', [1, 2, 3])),
      );
      await tester.tap(find.text(_en.storiesAddChoosePhoto));
      await tester.pumpAndSettle();
      expect(find.text(_en.storiesAddPhotoTooLarge), findsOneWidget);
    });

    testWidgets('a failed settings load shows Retry', (tester) async {
      kit.adapter.reply('GET', '/home/stories/settings', 500, {
        'message': 'Boom.',
      });
      await pumpPage(tester, FakeStoryMediaPicker());
      expect(find.text('Boom.'), findsOneWidget);
      stories.replyStories();
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(find.text(_en.storiesAddChoosePhoto), findsOneWidget);
    });
  });
}
