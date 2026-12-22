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
import 'package:luvzy_app/modules/stories/create/presentation/widgets/story_media_preview.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/shared/widgets/gradient_button.dart';
import 'package:luvzy_app/modules/stories/data/models/stories_models.dart';
import 'package:luvzy_app/modules/stories/data/services/image_picker_story_media_picker.dart';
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

    test('reports the share of the file sent while uploading', () async {
      stories.replyStories();
      await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
      picker.file = mediaFile('moment.jpg', [1, 2, 3, 4]);
      await after(
        const StoryMediaPickRequested(StoryMediaKind.photo),
        (s) => s is CreateStoryForm && s.media != null,
      );
      kit.adapter.reply('POST', '/home/stories', 201, {
        'data': storyJson(40, 1, 'Me', mine: true, status: 'pending'),
        'moderation_status': 'pending',
      });
      final seen = <CreateStoryState>[];
      final sub = bloc.stream.listen(seen.add);
      await after(const StorySubmitted('Hi'), (s) => s is CreateStoryPublished);
      await sub.cancel();
      final uploading = seen.whereType<CreateStoryForm>().where(
        (s) => s.phase == CreateStoryPhase.uploading,
      );
      expect(uploading.first.uploadProgress, 0);
      expect(uploading.last.uploadProgress, 1);
    });

    test('opened from the strip it goes straight to the gallery', () async {
      stories.replyStories();
      picker.file = mediaFile('moment.jpg', [1, 2, 3, 4]);
      final form =
          await after(
                const CreateStoryStarted(openGallery: true),
                (s) => s is CreateStoryForm && s.media != null,
              )
              as CreateStoryForm;
      expect(picker.asked, [StoryMediaKind.any]);
      expect(form.canSubmit, isTrue);
    });

    test('a refused Change keeps the file already chosen', () async {
      stories.replyStories(settings: {'enabled': true, 'max_image_bytes': 4});
      final good = mediaFile('good.jpg', [1, 2]);
      picker.file = good;
      await after(
        const CreateStoryStarted(openGallery: true),
        (s) => s is CreateStoryForm && s.media != null,
      );
      picker.file = mediaFile('big.jpg', [1, 2, 3, 4, 5]);
      final form =
          await after(
                const StoryMediaPickRequested(StoryMediaKind.any),
                (s) =>
                    s is CreateStoryForm &&
                    s.phase == CreateStoryPhase.idle &&
                    s.issue != null,
              )
              as CreateStoryForm;
      expect(form.issue!.problem, StoryMediaProblem.imageTooLarge);
      expect(form.media, good);
    });

    test('Retry tapped twice opens one gallery', () async {
      kit.adapter.reply('GET', '/home/stories/settings', 500, {
        'message': 'Boom.',
      });
      await after(
        const CreateStoryStarted(openGallery: true),
        (s) => s is CreateStoryFailure,
      );
      stories.replyStories();
      picker.file = mediaFile('moment.jpg', [1, 2]);
      final next = bloc.stream.firstWhere(
        (s) => s is CreateStoryForm && s.media != null,
      );
      bloc
        ..add(const CreateStoryRetried())
        ..add(const CreateStoryRetried());
      await next;
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(picker.asked, [StoryMediaKind.any]);
    });

    test('backing out of the first gallery closes the page', () async {
      stories.replyStories();
      picker.file = null;
      expect(
        await after(
          const CreateStoryStarted(openGallery: true),
          (s) => s is CreateStoryCancelled,
        ),
        isA<CreateStoryCancelled>(),
      );
    });

    test('sharing is ignored while nothing is chosen', () async {
      stories.replyStories();
      await after(const CreateStoryStarted(), (s) => s is CreateStoryForm);
      bloc.add(const StorySubmitted('x'));
      await Future<void>.delayed(Duration.zero);
      expect(kit.adapter.sent('POST', '/home/stories'), isEmpty);
    });
  });

  group('page', () {
    Future<GoRouter> pumpPage(
      WidgetTester tester,
      FakeStoryMediaPicker picker, {
      FakeUploadStory? upload,
    }) async {
      useTallScreen(tester);
      final router = await pumpRouted(
        tester,
        mediaAuth: stories.mediaAuth,
        initial: '/home',
        routes: [
          stubRoute('/home', 'home'),
          GoRoute(
            path: '/create',
            builder: (context, state) => BlocProvider(
              create: (_) =>
                  stories.createBloc(picker, upload: upload)
                    ..add(const CreateStoryStarted(openGallery: true)),
              child: const CreateStoryPage(),
            ),
          ),
        ],
      );
      // ignore: discarded_futures
      router.push<void>('/create');
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets(
      'opens the gallery at once and shares the photo (no caption field)',
      (tester) async {
        stories.replyStories();
        final picker = FakeStoryMediaPicker(
          mediaFile('moment.jpg', [1, 2, 3, 4]),
        );
        kit.adapter.reply('POST', '/home/stories', 201, {
          'data': storyJson(40, 1, 'Me', mine: true, status: 'pending'),
          'moderation_status': 'pending',
        });
        await pumpPage(tester, picker);
        // No in-between page: one gallery with photos and videos.
        expect(picker.asked, [StoryMediaKind.any]);
        expect(find.byType(StoryMediaPreview), findsOneWidget);
        expect(find.text(_en.storiesAddDropTitle), findsNothing);
        // Stories have no caption, as in Facebook stories.
        expect(find.byType(TextField), findsNothing);
        await tester.tap(find.text(_en.storiesAddShare));
        await tester.pump();
        // The file is read from disk on the real clock (when the multipart
        // body is built and again when it is sent): alternate real time and
        // frames until the upload has finished, bounded.
        for (
          var i = 0;
          i < 100 && find.text(_en.storiesAddSubmitted).evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        await tester.pumpAndSettle();
        expect(find.text(_en.storiesAddSubmitted), findsOneWidget);
        expect(find.text('home'), findsOneWidget);
        await settleToasts(tester);
      },
    );

    testWidgets('backing out of the gallery closes the page', (tester) async {
      stories.replyStories();
      final picker = FakeStoryMediaPicker();
      await pumpPage(tester, picker);
      expect(picker.asked, [StoryMediaKind.any]);
      expect(find.byType(CreateStoryPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('Change reopens the gallery and Close leaves', (tester) async {
      stories.replyStories();
      final first = mediaFile('one.jpg', [1, 2, 3, 4]);
      final picker = FakeStoryMediaPicker(first);
      await pumpPage(tester, picker);
      expect(find.byType(StoryMediaPreview), findsOneWidget);

      // Backing out of a second pick keeps the first file.
      picker.file = null;
      await tester.tap(find.text(_en.storiesAddChange));
      await tester.pumpAndSettle();
      expect(picker.asked, [StoryMediaKind.any, StoryMediaKind.any]);
      expect(
        tester.widget<StoryMediaPreview>(find.byType(StoryMediaPreview)).media,
        first,
      );

      final second = mediaFile('two.jpg', [5, 6, 7, 8]);
      picker.file = second;
      await tester.tap(find.text(_en.storiesAddChange));
      await tester.pumpAndSettle();
      expect(
        tester.widget<StoryMediaPreview>(find.byType(StoryMediaPreview)).media,
        second,
      );

      // A chosen file is unsaved: Close asks first.
      await tester.tap(find.byTooltip(_en.commonActionClose));
      await tester.pumpAndSettle();
      expect(find.text(_en.commonDiscardTitle), findsOneWidget);
      await tester.tap(find.text(_en.commonDiscardConfirm));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('system back with a chosen file asks; Cancel keeps it', (
      tester,
    ) async {
      stories.replyStories();
      final picker = FakeStoryMediaPicker(mediaFile('one.jpg', [1, 2, 3, 4]));
      await pumpPage(tester, picker);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(_en.commonDiscardTitle), findsOneWidget);
      await tester.tap(find.text(_en.commonActionCancel));
      await tester.pumpAndSettle();
      expect(find.text(_en.commonDiscardTitle), findsNothing);
      expect(find.byType(StoryMediaPreview), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.commonDiscardConfirm));
      await tester.pumpAndSettle();
      expect(find.byType(CreateStoryPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('Close with no file chosen leaves without asking', (
      tester,
    ) async {
      stories.replyStories(
        settings: {'enabled': true, 'max_image_bytes': 2 * 1024 * 1024},
      );
      final picker = FakeStoryMediaPicker(
        mediaFile('big.jpg', List.filled(2 * 1024 * 1024 + 1, 0)),
      );
      await pumpPage(tester, picker);
      expect(find.byType(StoryMediaPreview), findsNothing);
      await tester.tap(find.byTooltip(_en.commonActionClose));
      await tester.pumpAndSettle();
      expect(find.text(_en.commonDiscardTitle), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('shows upload progress, locks the form and retries a failure', (
      tester,
    ) async {
      stories.replyStories();
      final upload = FakeUploadStory();
      final media = mediaFile('moment.jpg', [1, 2, 3, 4]);
      final picker = FakeStoryMediaPicker(media);
      await pumpPage(tester, picker, upload: upload);
      await tester.tap(find.text(_en.storiesAddShare));
      await tester.pump();
      expect(
        tester.widget<GradientButton>(find.byType(GradientButton)).busy,
        isTrue,
      );
      expect(find.text(_en.storiesAddUploading(0)), findsOneWidget);

      upload.progress(.42);
      await tester.pump();
      expect(find.text(_en.storiesAddUploading(42)), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        .42,
      );

      // Busy: Share, Change and Close do nothing.
      await tester.tap(find.byType(GradientButton), warnIfMissed: false);
      await tester.tap(find.text(_en.storiesAddChange), warnIfMissed: false);
      await tester.tap(
        find.byTooltip(_en.commonActionClose),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(upload.calls, hasLength(1));
      expect(picker.asked, hasLength(1));
      expect(find.byType(CreateStoryPage), findsOneWidget);

      upload.progress(1);
      await tester.pump();
      expect(find.text(_en.storiesAddProcessing), findsOneWidget);
      expect(
        tester
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        isNull,
      );

      upload.fail(const Failure(FailureKind.unknown));
      await tester.pump();
      await tester.pump();
      expect(find.text(_en.commonActionRetry), findsOneWidget);
      expect(find.byType(StoryMediaPreview), findsOneWidget);
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pump();
      expect(upload.calls, hasLength(2));
      expect(upload.calls.last.media, media);
      expect(upload.calls.last.caption, '');

      upload.finish(
        StoryUploadResult(
          story: StoriesModels.story(storyJson(40, 1, 'Me', mine: true)),
          pendingReview: false,
        ),
      );
      await settleToasts(tester);
    });

    testWidgets('a 422 on the file shows near the picture, not as a toast', (
      tester,
    ) async {
      stories.replyStories();
      final upload = FakeUploadStory();
      await pumpPage(
        tester,
        FakeStoryMediaPicker(mediaFile('moment.jpg', [1, 2, 3, 4])),
        upload: upload,
      );
      await tester.tap(find.text(_en.storiesAddShare));
      await tester.pump();
      const message = 'The media field must be a file of type: jpeg, png.';
      upload.fail(
        const Failure(
          FailureKind.validation,
          fieldErrors: {
            'media': [message],
          },
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text(message), findsOneWidget);
      expect(find.byType(StoryMediaPreview), findsOneWidget);
    });

    testWidgets('says stories are not available when switched off', (
      tester,
    ) async {
      stories.replyStories(settings: {'enabled': false});
      final picker = FakeStoryMediaPicker();
      await pumpPage(tester, picker);
      expect(find.text(_en.storiesAddUnavailable), findsOneWidget);
      expect(picker.asked, isEmpty);
    });

    testWidgets('a too-large file says why and offers the gallery again', (
      tester,
    ) async {
      stories.replyStories(
        settings: {'enabled': true, 'max_image_bytes': 2 * 1024 * 1024},
      );
      final picker = FakeStoryMediaPicker(
        mediaFile('big.jpg', List.filled(2 * 1024 * 1024 + 1, 0)),
      );
      await pumpPage(tester, picker);
      // The message carries the server's own limit.
      expect(find.text(_en.storiesAddPhotoTooLarge('2 MB')), findsOneWidget);
      expect(find.byType(StoryMediaPreview), findsNothing);

      picker.file = mediaFile('small.jpg', [1]);
      await tester.tap(find.text(_en.storiesAddChooseGallery));
      await tester.pumpAndSettle();
      expect(find.byType(StoryMediaPreview), findsOneWidget);
      expect(find.text(_en.storiesAddPhotoTooLarge('2 MB')), findsNothing);
    });

    testWidgets('a failed settings load shows Retry, then the gallery', (
      tester,
    ) async {
      kit.adapter.reply('GET', '/home/stories/settings', 500, {
        'message': 'Boom.',
      });
      final picker = FakeStoryMediaPicker(mediaFile('moment.jpg', [1, 2]));
      await pumpPage(tester, picker);
      expect(find.text('Boom.'), findsOneWidget);
      expect(picker.asked, isEmpty);
      stories.replyStories();
      await tester.tap(find.text(_en.commonActionRetry));
      await tester.pumpAndSettle();
      expect(picker.asked, [StoryMediaKind.any]);
      expect(find.byType(StoryMediaPreview), findsOneWidget);
    });
  });

  group('gallery file type', () {
    test('uses the MIME type when there is one', () {
      expect(ImagePickerStoryMediaPicker.isVideoFile('video/mp4', 'a'), isTrue);
      expect(
        ImagePickerStoryMediaPicker.isVideoFile('image/jpeg', 'a.mp4'),
        isFalse,
      );
    });

    test('falls back to the extension', () {
      for (final name in ['clip.MP4', 'clip.webm', 'clip.mov', 'c.3gp']) {
        expect(ImagePickerStoryMediaPicker.isVideoFile(null, name), isTrue);
      }
      for (final name in ['photo.jpg', 'photo.webp', 'noextension']) {
        expect(ImagePickerStoryMediaPicker.isVideoFile('', name), isFalse);
      }
    });
  });
}
