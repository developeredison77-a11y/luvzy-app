import '../../core/api/media_auth.dart';

/// Where and how to load a video served by the API: the re-rooted URL and
/// the headers it needs (the token only on the API origin). Pass both to
/// `VideoPlayerController.networkUrl(source.uri, httpHeaders: source.headers)`.
class AuthVideoSource {
  const AuthVideoSource({required this.uri, required this.headers});

  final Uri uri;
  final Map<String, String> headers;

  static Future<AuthVideoSource> resolve(MediaAuth media, String url) async {
    final resolved = media.resolve(url);
    return AuthVideoSource(
      uri: Uri.parse(resolved),
      headers: await media.headersFor(resolved),
    );
  }
}
