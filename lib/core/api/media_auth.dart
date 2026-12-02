import 'api_support.dart';
import 'dio_api_client.dart';

/// Headers for media (photos, videos) served by the API. The single place
/// that decides whether a media request carries the member's token: only
/// URLs on the API origin get it, never a third-party host.
class MediaAuth {
  const MediaAuth(this._client);

  final DioApiClient _client;

  /// [url] re-rooted on the API origin when it is an API media URL.
  String resolve(String url) => ApiSupport.resolveMediaUrl(url);

  /// The bearer header for [url] when it is on the API origin, else empty.
  Future<Map<String, String>> headersFor(String url) async =>
      _client.isApiUrl(url) ? await _client.authHeaders() : const {};
}
