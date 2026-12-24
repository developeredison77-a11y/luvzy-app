import 'dart:async';

import '../../../../core/api/api_exception.dart';
import '../../../../core/api/api_upload.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/stories_page.dart';
import '../../domain/entities/story.dart';
import '../../domain/entities/story_activity.dart';
import '../../domain/entities/story_comment.dart';
import '../../domain/entities/story_media_file.dart';
import '../../domain/entities/story_report.dart';
import '../../domain/entities/story_settings.dart';
import '../../domain/entities/story_viewer.dart';
import '../../domain/repositories/stories_repository.dart';
import '../datasources/stories_remote_data_source.dart';
import '../models/stories_models.dart';

class StoriesRepositoryImpl implements StoriesRepository {
  StoriesRepositoryImpl({
    required StoriesRemoteDataSource remote,
    required RealtimeHub realtime,
  }) : _remote = remote,
       _realtime = realtime;

  final StoriesRemoteDataSource _remote;
  final RealtimeHub _realtime;
  final _activity = StreamController<StoryActivity>.broadcast();

  @override
  Future<StorySettings> settings() =>
      guardApi(() async => StoriesModels.settings(await _remote.settings()));

  @override
  Future<StoriesPage> feed({
    StoryFilter filter = StoryFilter.all,
    String? cursor,
  }) => guardApi(
    () async => StoriesModels.feed(
      await _remote.feed(filter: filter.wireName, cursor: cursor),
    ),
  );

  @override
  Future<List<Story>> mine() =>
      guardApi(() async => StoriesModels.stories(await _remote.mine()));

  @override
  Future<StoryUploadResult> upload(
    StoryMediaFile media, {
    String caption = '',
    StoryUploadProgress? onProgress,
  }) => guardApi(() async {
    final text = caption.trim();
    final file = await ApiUpload.file(
      field: 'media',
      path: media.path,
      filename: media.filename,
    );
    return StoriesModels.upload(
      await _remote.upload(
        file,
        caption: text.isEmpty ? null : text,
        onSendProgress: onProgress == null
            ? null
            : (sent, total) {
                if (total > 0) onProgress((sent / total).clamp(0.0, 1.0));
              },
      ),
    );
  });

  @override
  Future<void> delete(int storyId) =>
      guardApi(() async => _remote.delete(storyId));

  @override
  Future<void> markViewed(int storyId) =>
      guardApi(() async => _remote.markViewed(storyId));

  @override
  Future<int> react(int storyId, String? reaction) => guardApi(
    () async =>
        asInt((await _remote.react(storyId, reaction))['reaction_count']),
  );

  @override
  Future<CommentsPage> comments(int storyId, {int page = 1}) => guardApi(
    () async =>
        StoriesModels.commentsPage(await _remote.comments(storyId, page: page)),
  );

  @override
  Future<CommentsPage> replies(int storyId, int commentId, {int page = 1}) =>
      guardApi(
        () async => StoriesModels.commentsPage(
          await _remote.replies(storyId, commentId, page: page),
        ),
      );

  @override
  Future<StoryViewersPage> viewers(int storyId, {int page = 1}) => guardApi(
    () async =>
        StoriesModels.viewersPage(await _remote.viewers(storyId, page: page)),
  );

  @override
  Future<StoryComment> postComment(
    int storyId,
    String body, {
    int? parentId,
    required String idempotencyKey,
  }) => guardApi(() async {
    final payload = {'body': body, 'idempotency_key': idempotencyKey};
    final response = parentId == null
        ? await _remote.postComment(storyId, payload)
        : await _remote.postReply(storyId, parentId, payload);
    return StoriesModels.comment(response['data']);
  });

  @override
  Future<void> deleteComment(int storyId, int commentId) =>
      guardApi(() async => _remote.deleteComment(storyId, commentId));

  @override
  Future<StoryReportResult> report(
    int storyId,
    StoryReportCategory category, {
    String description = '',
  }) => guardApi(() async {
    final text = description.trim();
    final response = await _remote.report(storyId, {
      'category': category.wireName,
      if (text.isNotEmpty) 'description': text,
    });
    return StoryReportResult(
      duplicate: asBool(response['duplicate']),
      message: asStringOrNull(response['message']),
    );
  });

  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.stories});

  @override
  Stream<StoryActivity> watchActivity() => _activity.stream;

  @override
  void reportActivity(StoryActivity activity) {
    if (!_activity.isClosed) _activity.add(activity);
  }

  Future<void> dispose() => _activity.close();
}
