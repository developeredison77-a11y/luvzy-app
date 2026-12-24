import 'package:get_it/get_it.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/composition/app_module.dart';
import '../../core/navigation/app_routes.dart';
import '../../injection_container.dart';
import 'comments/presentation/bloc/comments_bloc.dart';
import 'comments/presentation/bloc/comments_event.dart';
import 'comments/presentation/pages/story_comments_page.dart';
import 'create/presentation/bloc/create_story_bloc.dart';
import 'create/presentation/bloc/create_story_event.dart';
import 'create/presentation/pages/create_story_page.dart';
import 'data/datasources/stories_remote_data_source.dart';
import 'data/repositories/stories_repository_impl.dart';
import 'data/services/image_picker_story_media_picker.dart';
import 'domain/repositories/stories_repository.dart';
import 'domain/services/story_media_picker.dart';
import 'domain/usecases/delete_story.dart';
import 'domain/usecases/delete_story_comment.dart';
import 'domain/usecases/get_my_stories.dart';
import 'domain/usecases/get_story_comments.dart';
import 'domain/usecases/get_story_feed.dart';
import 'domain/usecases/get_story_settings.dart';
import 'domain/usecases/get_story_viewers.dart';
import 'domain/usecases/mark_story_viewed.dart';
import 'domain/usecases/pick_story_media.dart';
import 'domain/usecases/post_story_comment.dart';
import 'domain/usecases/react_to_story.dart';
import 'domain/usecases/report_story.dart';
import 'domain/usecases/report_story_activity.dart';
import 'domain/usecases/upload_story.dart';
import 'domain/usecases/watch_story_activity.dart';
import 'domain/usecases/watch_story_changes.dart';
import 'mine/presentation/bloc/mine_bloc.dart';
import 'mine/presentation/bloc/mine_event.dart';
import 'mine/presentation/pages/my_stories_page.dart';
import 'rail/presentation/bloc/stories_rail_bloc.dart';
import 'viewers/presentation/bloc/story_viewers_bloc.dart';
import 'viewer/presentation/bloc/viewer_bloc.dart';
import 'viewer/presentation/bloc/viewer_event.dart';
import 'viewer/presentation/pages/story_viewer_page.dart';

/// Stories services, controllers and routes.
class StoriesModule extends AppModule {
  const StoriesModule();

  @override
  void register(GetIt sl) {
    sl
      ..registerLazySingleton(() => StoriesRemoteDataSource(sl()))
      ..registerLazySingleton<StoriesRepository>(
        () => StoriesRepositoryImpl(remote: sl(), realtime: sl()),
        dispose: (repository) =>
            (repository as StoriesRepositoryImpl).dispose(),
      )
      ..registerLazySingleton<StoryMediaPicker>(ImagePickerStoryMediaPicker.new)
      ..registerLazySingleton(() => DeleteStory(sl()))
      ..registerLazySingleton(() => DeleteStoryComment(sl()))
      ..registerLazySingleton(() => GetMyStories(sl()))
      ..registerLazySingleton(() => GetStoryComments(sl()))
      ..registerLazySingleton(() => GetStoryFeed(sl()))
      ..registerLazySingleton(() => GetStorySettings(sl()))
      ..registerLazySingleton(() => GetStoryViewers(sl()))
      ..registerLazySingleton(() => MarkStoryViewed(sl()))
      ..registerLazySingleton(() => PickStoryMedia(sl()))
      ..registerLazySingleton(() => PostStoryComment(sl()))
      ..registerLazySingleton(() => ReactToStory(sl()))
      ..registerLazySingleton(() => ReportStory(sl()))
      ..registerLazySingleton(() => ReportStoryActivity(sl()))
      ..registerLazySingleton(() => UploadStory(sl()))
      ..registerLazySingleton(() => WatchStoryActivity(sl()))
      ..registerLazySingleton(() => WatchStoryChanges(sl()))
      ..registerFactory(() => StoryViewersBloc(getViewers: sl()))
      ..registerFactory(
        () => CreateStoryBloc(
          getSettings: sl(),
          pickMedia: sl(),
          uploadStory: sl(),
          reportActivity: sl(),
        ),
      )
      ..registerFactory(
        () => MineBloc(
          getMine: sl(),
          deleteStory: sl(),
          watchChanges: sl(),
          watchActivity: sl(),
          reportActivity: sl(),
        ),
      )
      ..registerFactory(
        () => ViewerBloc(
          getSettings: sl(),
          getFeed: sl(),
          getMine: sl(),
          markViewed: sl(),
          reactToStory: sl(),
          reportStory: sl(),
          deleteStory: sl(),
          watchChanges: sl(),
          watchActivity: sl(),
          reportActivity: sl(),
        ),
      )
      ..registerFactory(
        () => StoriesRailBloc(
          getFeed: sl(),
          getMine: sl(),
          getSettings: sl(),
          watchChanges: sl(),
          watchActivity: sl(),
        ),
      )
      ..registerFactory(
        () => CommentsBloc(
          getComments: sl(),
          postComment: sl(),
          deleteComment: sl(),
          reportActivity: sl(),
        ),
      );
  }

  @override
  List<RouteBase> routes() => [
    GoRoute(
      path: AppRoutes.createStory,
      builder: (_, _) => BlocProvider(
        create: (_) =>
            sl<CreateStoryBloc>()
              ..add(const CreateStoryStarted(openGallery: true)),
        child: const CreateStoryPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.myStories,
      builder: (_, _) => BlocProvider(
        create: (_) => sl<MineBloc>()..add(const MineStarted()),
        child: const MyStoriesPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.storyComments,
      builder: (_, state) => BlocProvider(
        create: (_) => sl<CommentsBloc>()
          ..add(
            CommentsStarted(
              int.tryParse(state.pathParameters[AppRoutes.idParam] ?? '') ?? 0,
            ),
          ),
        child: const StoryCommentsPage(),
      ),
    ),
    GoRoute(
      path: AppRoutes.storyViewer,
      builder: (_, state) => BlocProvider(
        create: (_) => sl<ViewerBloc>()
          ..add(
            ViewerStarted(
              int.tryParse(state.pathParameters[AppRoutes.idParam] ?? '') ?? 0,
            ),
          ),
        child: const StoryViewerPage(),
      ),
    ),
  ];
}
