import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:luvzy_app/core/api/dio_api_client.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/modules/stories/data/datasources/stories_remote_data_source.dart';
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
import 'package:luvzy_app/modules/stories/stories_module.dart';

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
      await create.close();
      await mine.close();
      await viewer.close();
      await comments.close();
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
      expect(page.items.single.isFollowing, isTrue);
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
}
