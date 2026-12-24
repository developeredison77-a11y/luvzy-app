import 'dart:async';

import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/modules/stories/comments/presentation/bloc/comments_bloc.dart';
import 'package:luvzy_app/modules/stories/create/presentation/bloc/create_story_bloc.dart';
import 'package:luvzy_app/modules/stories/data/datasources/stories_remote_data_source.dart';
import 'package:luvzy_app/modules/stories/data/repositories/stories_repository_impl.dart';
import 'package:luvzy_app/modules/stories/domain/entities/story_media_file.dart';
import 'package:luvzy_app/modules/stories/domain/services/story_media_picker.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/delete_story.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/delete_story_comment.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/get_my_stories.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/get_story_comments.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/get_story_feed.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/get_story_settings.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/get_story_viewers.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/mark_story_viewed.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/pick_story_media.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/post_story_comment.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/react_to_story.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/report_story.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/report_story_activity.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/upload_story.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/watch_story_activity.dart';
import 'package:luvzy_app/modules/stories/domain/usecases/watch_story_changes.dart';
import 'package:luvzy_app/modules/stories/mine/presentation/bloc/mine_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/viewer/presentation/bloc/viewer_bloc.dart';
import 'package:luvzy_app/modules/stories/viewers/presentation/bloc/story_viewers_bloc.dart';

import '../support/module_test_kit.dart';

/// One story as the API sends it.
Map<String, Object?> storyJson(
  int id,
  int authorId,
  String author, {
  bool mine = false,
  bool viewed = false,
  bool following = false,
  String status = 'approved',
  String? reaction,
  String media = 'image',
  String? caption,
  String? rejectionReason,
  String? approvedAt,
}) => {
  'id': id,
  'user_id': authorId,
  'author': {
    'id': authorId,
    'name': author,
    'age': 25,
    'city': 'Pune',
    'online': true,
    'photo': null,
  },
  'caption': caption ?? 'Caption $id',
  'media_type': media,
  'media_url': 'https://api.test/api/v1/home/stories/$id/media',
  'status': status,
  'created_at': '2026-11-19T08:00:00+00:00',
  'published_at': '2026-11-19T08:00:00+00:00',
  'expires_at': '2026-11-20T08:00:00+00:00',
  'is_mine': mine,
  'is_following': following,
  'viewed': viewed,
  'view_count': 3,
  'reaction': reaction,
  'reaction_count': 1,
  'comment_count': 2,
  'approved_at': approvedAt,
  'rejection_reason': rejectionReason,
};

/// One comment as the API sends it.
Map<String, Object?> commentJson(
  int id,
  String body, {
  int? parent,
  bool mine = false,
  int replies = 0,
  String? photo,
}) => {
  'id': id,
  'parent_id': parent,
  'body': body,
  'created_at': '2026-11-19T09:00:00+00:00',
  'can_delete': mine,
  'reply_count': replies,
  'author': {'id': mine ? 1 : 9, 'name': mine ? 'Test' : 'Ana', 'photo': photo},
};

/// One viewer row as the API sends it.
Map<String, Object?> viewerJson(
  int id,
  String name, {
  String? photo,
  String? reaction,
}) => {
  'id': id,
  'viewer': {'id': 100 + id, 'name': name, 'photo': photo},
  'viewed_at': '2026-11-19T09:00:00+00:00',
  'reaction': reaction,
};

/// One page of viewers as the API sends it (the paginator sits under data).
Map<String, Object?> viewersPageJson(
  List<Map<String, Object?>> rows, {
  int page = 1,
  int lastPage = 1,
  int? total,
}) => {
  'data': {
    'current_page': page,
    'per_page': 20,
    'total': total ?? rows.length,
    'last_page': lastPage,
    'data': rows,
  },
};

/// A picker that hands back [file] (or null for backing out).
class FakeStoryMediaPicker implements StoryMediaPicker {
  FakeStoryMediaPicker([this.file]);

  StoryMediaFile? file;
  final asked = <StoryMediaKind>[];

  @override
  Future<StoryMediaFile?> pick(StoryMediaKind kind) async {
    asked.add(kind);
    return file;
  }
}

/// An upload the test finishes by hand: each call waits on its own
/// completer and can be told how much was sent.
class FakeUploadStory implements UploadStory {
  final calls = <({StoryMediaFile media, String caption})>[];
  final _completers = <Completer<StoryUploadResult>>[];
  StoryUploadProgress? _onProgress;

  void progress(double fraction) => _onProgress?.call(fraction);

  void finish(StoryUploadResult result) => _completers.last.complete(result);

  void fail(Failure failure) => _completers.last.completeError(failure);

  @override
  Future<StoryUploadResult> call(
    StoryMediaFile media, {
    String caption = '',
    StoryUploadProgress? onProgress,
  }) {
    calls.add((media: media, caption: caption));
    _onProgress = onProgress;
    final completer = Completer<StoryUploadResult>();
    _completers.add(completer);
    return completer.future;
  }
}

/// The stories module wired over [kit]'s fake API and realtime hub.
class StoriesKit {
  StoriesKit(this.kit)
    : repository = StoriesRepositoryImpl(
        remote: StoriesRemoteDataSource(kit.api),
        realtime: kit.hub,
      );

  final ModuleTestKit kit;
  final StoriesRepositoryImpl repository;

  MediaAuth get mediaAuth => MediaAuth(kit.api);

  /// Answers the stories calls the rail and the viewer make. A null [feed]
  /// serves one story by Ana; [mine] is the member's own stories.
  void replyStories({
    List<Map<String, Object?>>? feed,
    List<Map<String, Object?>> mine = const [],
    Map<String, Object?> settings = const {
      'enabled': true,
      'comments_enabled': true,
      'reactions_enabled': true,
    },
    String? nextCursor,
  }) {
    kit.adapter
      ..reply('GET', '/home/stories/settings', 200, settings)
      ..reply('GET', '/home/stories', 200, {
        'data': feed ?? [storyJson(11, 9, 'Ana', caption: 'Golden hour')],
        'next_cursor': nextCursor,
      })
      ..reply('GET', '/home/stories/mine', 200, {'data': mine});
  }

  StoriesRailBloc railBloc({DateTime Function()? now}) => StoriesRailBloc(
    getFeed: GetStoryFeed(repository),
    getMine: GetMyStories(repository),
    getSettings: GetStorySettings(repository),
    watchChanges: WatchStoryChanges(repository),
    watchActivity: WatchStoryActivity(repository),
    now: now,
  );

  ViewerBloc viewerBloc() => ViewerBloc(
    getSettings: GetStorySettings(repository),
    getFeed: GetStoryFeed(repository),
    getMine: GetMyStories(repository),
    markViewed: MarkStoryViewed(repository),
    reactToStory: ReactToStory(repository),
    reportStory: ReportStory(repository),
    deleteStory: DeleteStory(repository),
    watchChanges: WatchStoryChanges(repository),
    watchActivity: WatchStoryActivity(repository),
    reportActivity: ReportStoryActivity(repository),
  );

  StoryViewersBloc viewersBloc() =>
      StoryViewersBloc(getViewers: GetStoryViewers(repository));

  CommentsBloc commentsBloc({String Function()? newKey}) => CommentsBloc(
    getComments: GetStoryComments(repository),
    postComment: PostStoryComment(repository),
    deleteComment: DeleteStoryComment(repository),
    reportActivity: ReportStoryActivity(repository),
    newKey: newKey ?? (() => 'key-${_keys++}'),
  );

  CreateStoryBloc createBloc(StoryMediaPicker picker, {UploadStory? upload}) =>
      CreateStoryBloc(
        getSettings: GetStorySettings(repository),
        pickMedia: PickStoryMedia(picker),
        uploadStory: upload ?? UploadStory(repository),
        reportActivity: ReportStoryActivity(repository),
      );

  MineBloc mineBloc() => MineBloc(
    getMine: GetMyStories(repository),
    deleteStory: DeleteStory(repository),
    watchChanges: WatchStoryChanges(repository),
    watchActivity: WatchStoryActivity(repository),
    reportActivity: ReportStoryActivity(repository),
  );

  ReportStoryActivity get reportActivity => ReportStoryActivity(repository);

  int _keys = 0;

  Future<void> dispose() => repository.dispose();
}
