import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:luvzy_app/core/api/api_upload.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/modules/stories/data/datasources/stories_remote_data_source.dart';
import 'package:luvzy_app/modules/stories/data/models/stories_models.dart';
import 'package:luvzy_app/modules/stories/data/repositories/stories_repository_impl.dart';
import 'package:luvzy_app/modules/stories/domain/entities/stories_page.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_check.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_file.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_report.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_settings.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_bloc.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_bloc.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_bloc.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/stories_module.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesRepositoryImpl repository;
  setUp(() {
    kit = ModuleTestKit();
    repository = StoriesRepositoryImpl(
      remote: StoriesRemoteDataSource(kit.api),
      realtime: kit.hub,
    );
  });
  tearDown(() async {
    await repository.dispose();
    await kit.dispose();
  });

  test(
    'module constructs and disposes its controllers and repository',
    () async {
      final locator = GetIt.asNewInstance();
      locator.registerSingleton<DioApiClient>(kit.api);
      locator.registerSingleton<RealtimeHub>(kit.hub);
      const StoriesModule().register(locator);
      final create = locator<CreateStoryBloc>();
      final mine = locator<MineBloc>();
      final viewer = locator<ViewerBloc>();
      final comments = locator<CommentsBloc>();
      final rail = locator<StoriesRailBloc>();
      await create.close();
      await mine.close();
      await viewer.close();
      await comments.close();
      await rail.close();
      await locator.reset();
    },
  );

  test(
    'feed retains cursor, filter, story visibility and private media URL',
    () async {
      kit.adapter.reply('GET', '/home/stories', 200, {
        'data': [
          {
            'id': 4,
            'author': {'id': 2, 'name': 'Mira'},
            'media_type': 'video',
            'media_url': '/api/v1/home/stories/4/media',
            'status': 'approved',
            'is_following': true,
            'viewed': true,
          },
        ],
        'next_cursor': 'next',
      });
      final page = await repository.feed(
        filter: StoryFilter.following,
        cursor: 'old',
      );
      final request = kit.adapter.sent('GET', '/home/stories').single;
      expect(request.uri.queryParameters, {
        'filter': 'following',
        'cursor': 'old',
      });
      expect(page.nextCursor, 'next');
      expect(page.items.single.isVideo, isTrue);
      expect(page.items.single.isFavourite, isTrue);
      expect(page.items.single.viewed, isTrue);
      expect(
        page.items.single.mediaUrl,
        startsWith('https://api.test/api/v1/'),
      );
    },
  );

  test(
    'comment retries carry the supplied key and replies use their parent',
    () async {
      kit.adapter.reply('POST', '/home/stories/4/comments/8/replies', 201, {
        'data': {
          'id': 9,
          'parent_id': 8,
          'body': 'Hello',
          'author': {'id': 2, 'name': 'Mira'},
        },
      });
      final comment = await repository.postComment(
        4,
        'Hello',
        parentId: 8,
        idempotencyKey: 'key-1',
      );
      expect(comment.parentId, 8);
      expect(
        kit.adapter
            .sent('POST', '/home/stories/4/comments/8/replies')
            .single
            .json,
        {'body': 'Hello', 'idempotency_key': 'key-1'},
      );
    },
  );

  test('reports send selected category and trim description', () async {
    kit.adapter.reply('POST', '/home/stories/4/reports', 200, {
      'duplicate': true,
    });
    final result = await repository.report(
      4,
      StoryReportCategory.spam,
      description: '  unwanted  ',
    );
    expect(result.duplicate, isTrue);
    expect(kit.adapter.sent('POST', '/home/stories/4/reports').single.json, {
      'category': 'spam',
      'description': 'unwanted',
    });
  });

  test('media validation uses the configured size and duration boundaries', () {
    const settings = StorySettings(
      maxImageBytes: 100,
      maxVideoBytes: 500,
      maxVideoSeconds: 10,
    );
    StoryMediaFile file(
      String name,
      StoryMedia kind,
      int bytes, [
      double? seconds,
    ]) => StoryMediaFile(
      path: '/tmp/file',
      filename: name,
      kind: kind,
      sizeBytes: bytes,
      durationSeconds: seconds,
    );
    expect(
      StoryMediaCheck.validate(file('a.jpg', StoryMedia.image, 100), settings),
      isNull,
    );
    expect(
      StoryMediaCheck.validate(
        file('a.jpg', StoryMedia.image, 101),
        settings,
      )?.problem,
      StoryMediaProblem.imageTooLarge,
    );
    expect(
      StoryMediaCheck.validate(
        file('a.mp4', StoryMedia.video, 500, 10),
        settings,
      ),
      isNull,
    );
    expect(
      StoryMediaCheck.validate(
        file('a.mp4', StoryMedia.video, 500, 10.1),
        settings,
      )?.problem,
      StoryMediaProblem.videoTooLong,
    );
    expect(
      StoryMediaCheck.validate(
        file('a.exe', StoryMedia.image, 1),
        settings,
      )?.problem,
      StoryMediaProblem.unsupportedType,
    );
    expect(
      StoryMediaCheck.validate(
        file('a.jpg', StoryMedia.image, 0),
        settings,
      )?.problem,
      StoryMediaProblem.empty,
    );
  });

  group('upload limits from the server', () {
    StoryMediaFile file(String name, StoryMedia kind) => StoryMediaFile(
      path: '/tmp/file',
      filename: name,
      kind: kind,
      sizeBytes: 10,
    );

    test('settings read the published formats and keep flat fields', () {
      final settings = StoriesModels.settings({
        'max_image_bytes': 10485760,
        'max_video_bytes': 41943040,
        'max_video_seconds': 60,
        'upload_limits': {
          'max_image_bytes': 10485760,
          'image_types': ['image/jpeg', 'image/gif', 'image/heic'],
          'image_extensions': ['jpg', 'jpeg', 'gif', 'heic'],
          'video_types': ['video/mp4'],
          'video_extensions': ['mp4'],
        },
      });
      expect(settings.maxImageBytes, 10485760);
      expect(settings.maxVideoBytes, 41943040);
      expect(settings.uploadLimits.imageFormatLabel, 'JPG, GIF or HEIC');
      expect(settings.uploadLimits.videoFormatLabel, 'MP4');
      expect(
        StoryMediaCheck.validate(file('a.gif', StoryMedia.image), settings),
        isNull,
      );
      expect(
        StoryMediaCheck.validate(file('a.heic', StoryMedia.image), settings),
        isNull,
      );
      expect(
        StoryMediaCheck.validate(file('a.webm', StoryMedia.video), settings),
        isA<StoryMediaIssue>(),
      );
    });

    test('an old server keeps today\'s formats and hint text', () {
      final settings = StoriesModels.settings({'enabled': true});
      expect(settings.uploadLimits.imageFormatLabel, 'JPG, PNG or WebP');
      expect(settings.uploadLimits.videoFormatLabel, 'MP4 or WebM');
      expect(
        StoryMediaCheck.validate(file('a.png', StoryMedia.image), settings),
        isNull,
      );
      expect(
        StoryMediaCheck.validate(
          file('a.gif', StoryMedia.image),
          settings,
        )?.problem,
        StoryMediaProblem.unsupportedType,
      );
    });
  });

  group('upload and verbs', () {
    File pickedFile(String name, List<int> bytes) {
      final dir = Directory.systemTemp.createTempSync('luvzy_story');
      addTearDown(() {
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows keeps an uploaded file open a little longer.
        }
      });
      return File('${dir.path}${Platform.pathSeparator}$name')
        ..writeAsBytesSync(bytes);
    }

    test(
      'upload sends multipart media and caption with the upload timeout',
      () async {
        final file = pickedFile('moment.jpg', [1, 2, 3, 4]);
        kit.adapter.reply('POST', '/home/stories', 201, {
          'data': storyJson(40, 1, 'Test User', mine: true, status: 'pending'),
          'moderation_status': 'pending',
        });
        final result = await repository.upload(
          StoryMediaFile(
            path: file.path,
            filename: 'moment.jpg',
            kind: StoryMedia.image,
            sizeBytes: 4,
          ),
          caption: '  Sunset  ',
        );
        final request = kit.adapter.sent('POST', '/home/stories').single;
        expect(request.body, isNull);
        expect(request.form!.fields.single.key, 'caption');
        expect(request.form!.fields.single.value, 'Sunset');
        final part = request.form!.files.single;
        expect(part.key, 'media');
        expect(part.value.filename, 'moment.jpg');
        expect(part.value.length, 4);
        expect(request.timeout, StoriesRemoteDataSource.uploadTimeout);
        expect(
          StoriesRemoteDataSource.uploadTimeout,
          greaterThan(const Duration(minutes: 1)),
        );
        expect(request.headers['authorization'], 'Bearer test-token');
        expect(result.pendingReview, isTrue);
        expect(result.story.status, StoryStatus.pending);
      },
    );

    test('the parser reads rejection_reason and approved_at, else null', () {
      final rejected = StoriesModels.story(
        storyJson(
          1,
          1,
          'Me',
          mine: true,
          status: 'rejected',
          rejectionReason: 'Blurry',
          approvedAt: '2026-11-19T09:00:00+00:00',
        ),
      );
      expect(rejected.rejectionReason, 'Blurry');
      expect(
        rejected.approvedAt,
        DateTime.parse('2026-11-19T09:00:00+00:00').toLocal(),
      );
      final plain = StoriesModels.story(storyJson(2, 1, 'Me', mine: true));
      expect(plain.rejectionReason, isNull);
      expect(plain.approvedAt, isNull);
      final blank = StoriesModels.story({
        ...storyJson(3, 1, 'Me', mine: true),
        'rejection_reason': '  ',
        'approved_at': 'not a date',
      });
      expect(blank.rejectionReason, isNull);
      expect(blank.approvedAt, isNull);
      final missing = {...storyJson(4, 1, 'Me')}
        ..remove('approved_at')
        ..remove('rejection_reason');
      expect(StoriesModels.story(missing).rejectionReason, isNull);
    });

    test('an empty caption sends no caption field', () async {
      final file = pickedFile('clip.mp4', [9]);
      kit.adapter.reply('POST', '/home/stories', 201, {
        'data': storyJson(41, 1, 'Test User', mine: true),
        'moderation_status': 'approved',
      });
      final result = await repository.upload(
        StoryMediaFile(
          path: file.path,
          filename: 'clip.mp4',
          kind: StoryMedia.video,
          sizeBytes: 1,
        ),
        caption: '   ',
      );
      final request = kit.adapter.sent('POST', '/home/stories').single;
      expect(request.form!.fields, isEmpty);
      expect(result.pendingReview, isFalse);
    });

    test('a picked file streams from disk and its type is detected', () async {
      final file = pickedFile('pic.PNG', [5, 6, 7]);
      final upload = await ApiUpload.file(field: 'media', path: file.path);
      expect(upload.filename, 'pic.PNG');
      expect(upload.contentType, 'image/png');
      expect(upload.length, 3);
      expect(await upload.open().expand((b) => b).toList(), [5, 6, 7]);
    });

    test(
      'feed passes the cursor; view, reaction, comment, delete and report use the right verbs',
      () async {
        kit.adapter
          ..reply('GET', '/home/stories', 200, {
            'data': [storyJson(1, 9, 'A')],
            'next_cursor': 'abc',
          })
          ..reply('POST', '/home/stories/1/view', 200, {'viewed': true})
          ..reply('PUT', '/home/stories/1/reaction', 200, {
            'active': true,
            'reaction': '🔥',
            'reaction_count': 4,
          })
          ..reply('GET', '/home/stories/1/comments', 200, {
            'data': {
              'data': [commentJson(5, 'Nice', replies: 1)],
              'current_page': 1,
              'last_page': 2,
            },
          })
          ..reply('DELETE', '/home/stories/1', 200, {
            'message': 'Story deleted.',
          })
          ..reply('POST', '/home/stories/1/reports', 201, {
            'message': 'Story reported for review.',
            'duplicate': false,
          });
        final page = await repository.feed(cursor: 'prev');
        expect(page.nextCursor, 'abc');
        expect(
          kit.adapter.sent('GET', '/home/stories').single.uri.queryParameters,
          {'filter': 'all', 'cursor': 'prev'},
        );
        await repository.markViewed(1);
        expect(kit.adapter.sent('POST', '/home/stories/1/view'), hasLength(1));
        expect(await repository.react(1, '🔥'), 4);
        expect(
          kit.adapter.sent('PUT', '/home/stories/1/reaction').single.json,
          {'reaction': '🔥', 'active': true},
        );
        await repository.react(1, null);
        expect(kit.adapter.sent('PUT', '/home/stories/1/reaction').last.json, {
          'reaction': null,
          'active': false,
        });
        final comments = await repository.comments(1);
        expect(comments.hasMore, isTrue);
        expect(comments.items.single.replyCount, 1);
        await repository.delete(1);
        expect(kit.adapter.sent('DELETE', '/home/stories/1'), hasLength(1));
        final report = await repository.report(1, StoryReportCategory.spam);
        expect(report.message, 'Story reported for review.');
        expect(report.duplicate, isFalse);
        expect(
          kit.adapter.sent('POST', '/home/stories/1/reports').single.json,
          {'category': 'spam'},
        );
      },
    );

    test('a report answer without a message keeps it null', () async {
      kit.adapter.reply('POST', '/home/stories/2/reports', 200, {
        'duplicate': true,
      });
      final report = await repository.report(2, StoryReportCategory.other);
      expect(report.message, isNull);
      expect(report.duplicate, isTrue);
    });

    test('reaction set matches the backend allow-list', () {
      expect(storyReactions, ['❤️', '😂', '😮', '😍', '😢', '🔥']);
    });
  });
}
