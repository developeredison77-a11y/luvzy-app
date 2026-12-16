import 'api_support.dart';
import 'dio_api_client.dart';
import 'member_photo_size.dart';

/// Headers for media (photos, videos) served by the API. The single place
/// that decides whether a media request carries the member's token: only
/// URLs on the API origin get it, never a third-party host.
class MediaAuth {
  MediaAuth(this._client);

  final DioApiClient _client;

  /// The API-origin headers from the last [headersFor], so an image that
  /// scrolls back into view can draw from the image cache at once instead of
  /// showing its placeholder while the token is read again.
  Map<String, String>? _lastApiHeaders;

  /// [url] re-rooted on the API origin when it is an API media URL.
  String resolve(String url) => ApiSupport.resolveMediaUrl(url);

  /// [url] asking for the smaller photo size that covers a [widthPx] x
  /// [heightPx] box, when it is a member photo on the API origin; any other
  /// URL is returned unchanged.
  String sized(String url, int widthPx, int heightPx) => _client.isApiUrl(url)
      ? MemberPhotoSize.sized(url, widthPx, heightPx)
      : url;

  /// The bearer header for [url] when it is on the API origin, else empty.
  Future<Map<String, String>> headersFor(String url) async {
    if (!_client.isApiUrl(url)) return const {};
    final headers = await _client.authHeaders();
    _lastApiHeaders = headers;
    return headers;
  }

  /// The headers [headersFor] would give, known without waiting: empty for a
  /// third-party URL, the last API-origin headers for an API URL, or null
  /// when none were read yet. Callers still confirm with [headersFor] (the
  /// token can change).
  Map<String, String>? knownHeadersFor(String url) =>
      _client.isApiUrl(url) ? _lastApiHeaders : const {};
}
