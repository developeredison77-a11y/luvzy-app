import '../../../../core/api/api_support.dart';
import '../../../../core/api/api_upload.dart';
import '../../../../core/api/dio_api_client.dart';

/// Story endpoints. Answers are returned as received; the repository maps
/// them.
class StoriesRemoteDataSource {
  const StoriesRemoteDataSource(this._api);

  /// A video can be large and the server inspects it before answering.
  static const uploadTimeout = Duration(minutes: 3);

  final DioApiClient _api;

  /// `GET /home/stories/settings`.
  Future<Map<String, Object?>> settings() => _api.get(ApiSupport.storySettings);

  /// `GET /home/stories?filter=&cursor=`.
  Future<Map<String, Object?>> feed({required String filter, String? cursor}) =>
      _api.get(ApiSupport.stories, query: {'filter': filter, 'cursor': cursor});

  /// `GET /home/stories/mine`.
  Future<Map<String, Object?>> mine() => _api.get(ApiSupport.myStories);

  /// `POST /home/stories` as multipart (`media` file, optional `caption`).
  Future<Map<String, Object?>> upload(
    ApiUpload media, {
    String? caption,
    void Function(int sent, int total)? onSendProgress,
  }) => _api.postMultipart(
    ApiSupport.stories,
    uploads: [media],
    fields: {if (caption != null) 'caption': caption},
    timeout: uploadTimeout,
    onSendProgress: onSendProgress,
  );

  /// `DELETE /home/stories/{id}`.
  Future<Map<String, Object?>> delete(int id) =>
      _api.delete(ApiSupport.story(id));

  /// `POST /home/stories/{id}/view`.
  Future<Map<String, Object?>> markViewed(int id) =>
      _api.post(ApiSupport.storyView(id));

  /// `PUT /home/stories/{id}/reaction {reaction, active}`.
  Future<Map<String, Object?>> react(int id, String? reaction) => _api.put(
    ApiSupport.storyReaction(id),
    body: {'reaction': reaction, 'active': reaction != null},
  );

  /// `GET /home/stories/{id}/comments?page=`.
  Future<Map<String, Object?>> comments(int id, {required int page}) =>
      _api.get(ApiSupport.storyComments(id), query: {'page': page});

  /// `GET /home/stories/{id}/comments/{comment}/replies?page=`.
  Future<Map<String, Object?>> replies(
    int id,
    int commentId, {
    required int page,
  }) => _api.get(ApiSupport.storyReplies(id, commentId), query: {'page': page});

  /// `GET /home/stories/{id}/viewers?page=` (owner only).
  Future<Map<String, Object?>> viewers(int id, {required int page}) =>
      _api.get(ApiSupport.storyViewers(id), query: {'page': page});

  /// `POST /home/stories/{id}/comments`.
  Future<Map<String, Object?>> postComment(int id, Map<String, Object?> body) =>
      _api.post(ApiSupport.storyComments(id), body: body);

  /// `POST /home/stories/{id}/comments/{comment}/replies`.
  Future<Map<String, Object?>> postReply(
    int id,
    int commentId,
    Map<String, Object?> body,
  ) => _api.post(ApiSupport.storyReplies(id, commentId), body: body);

  /// `DELETE /home/stories/{id}/comments/{comment}`.
  Future<Map<String, Object?>> deleteComment(int id, int commentId) =>
      _api.delete(ApiSupport.storyComment(id, commentId));

  /// `POST /home/stories/{id}/reports`.
  Future<Map<String, Object?>> report(int id, Map<String, Object?> body) =>
      _api.post(ApiSupport.storyReports(id), body: body);
}
