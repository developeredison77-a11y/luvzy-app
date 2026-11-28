import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/customer_api.dart';
import '../../../core/utils/json_read.dart';
import 'story_models.dart';

final storyRepositoryProvider = Provider<StoryRepository>(
  (ref) => StoryRepository(ref.watch(customerApiProvider)),
);

class StoryRepository {
  const StoryRepository(this._api);
  final CustomerApi _api;

  Story _story(Object? json) =>
      Story.fromJson(json, resolveUrl: _api.resolveUrl);

  Future<StorySettings> settings() async =>
      StorySettings.fromJson(await _api.get('/home/stories/settings'));

  /// `GET /home/stories` (cursor paginated).
  Future<StoriesPage> feed({String filter = 'all', String? cursor}) async {
    final response = await _api.get(
      '/home/stories',
      query: {'filter': filter, 'cursor': cursor},
    );
    return StoriesPage(
      items: asList(response['data']).map(_story).toList(growable: false),
      nextCursor: asStringOrNull(response['next_cursor']),
    );
  }

  /// `GET /home/stories/mine`.
  Future<List<Story>> mine() async {
    final response = await _api.get('/home/stories/mine');
    return asList(response['data']).map(_story).toList(growable: false);
  }

  /// `POST /home/stories` as multipart (`media` file, optional `caption`).
  Future<StoryUploadResult> upload(
    ApiUpload media, {
    String caption = '',
  }) async {
    final response = await _api.postMultipart(
      '/home/stories',
      uploads: [media],
      fields: {if (caption.trim().isNotEmpty) 'caption': caption.trim()},
      timeout: const Duration(minutes: 3),
    );
    return StoryUploadResult(
      story: _story(response['data']),
      pendingReview: asString(response['moderation_status']) == 'pending',
    );
  }

  Future<void> delete(int id) async {
    await _api.delete('/home/stories/$id');
  }

  Future<void> markViewed(int id) async {
    await _api.post('/home/stories/$id/view');
  }

  /// `PUT /home/stories/{id}/reaction`. Returns the new reaction count.
  Future<int> react(int id, String? reaction) async {
    final response = await _api.put(
      '/home/stories/$id/reaction',
      body: {'reaction': reaction, 'active': reaction != null},
    );
    return asInt(response['reaction_count']);
  }

  /// Top-level comments. The backend nests the paginator under `data`.
  Future<CommentsPage> comments(int storyId, {int page = 1}) async =>
      _commentsPage(
        await _api.get(
          '/home/stories/$storyId/comments',
          query: {'page': page},
        ),
      );

  Future<CommentsPage> replies(
    int storyId,
    int commentId, {
    int page = 1,
  }) async => _commentsPage(
    await _api.get(
      '/home/stories/$storyId/comments/$commentId/replies',
      query: {'page': page},
    ),
  );

  CommentsPage _commentsPage(Map<String, Object?> response) {
    final data = asMap(response['data']);
    return CommentsPage(
      items: asList(data['data']).map(StoryComment.fromJson).toList(),
      currentPage: asInt(data['current_page'], 1),
      lastPage: asInt(data['last_page'], 1),
    );
  }

  Future<StoryComment> addComment(
    int storyId,
    String body, {
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/home/stories/$storyId/comments',
      body: {'body': body, 'idempotency_key': idempotencyKey},
    );
    return StoryComment.fromJson(response['data']);
  }

  Future<StoryComment> addReply(
    int storyId,
    int commentId,
    String body, {
    required String idempotencyKey,
  }) async {
    final response = await _api.post(
      '/home/stories/$storyId/comments/$commentId/replies',
      body: {'body': body, 'idempotency_key': idempotencyKey},
    );
    return StoryComment.fromJson(response['data']);
  }

  Future<void> deleteComment(int storyId, int commentId) async {
    await _api.delete('/home/stories/$storyId/comments/$commentId');
  }

  /// Returns the server's confirmation message.
  Future<String> report(
    int storyId,
    String category, {
    String description = '',
  }) async {
    final response = await _api.post(
      '/home/stories/$storyId/reports',
      body: {
        'category': category,
        if (description.trim().isNotEmpty) 'description': description.trim(),
      },
    );
    return asString(response['message'], 'Story reported for review.');
  }
}
