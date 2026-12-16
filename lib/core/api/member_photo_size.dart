/// The smaller server-side size of a member photo that still covers a box.
///
/// The API serves `size=thumb` (max 240 px wide) and `size=card` (max 480 px
/// wide) next to the full photo. A server that does not know the parameter
/// ignores it and returns the full photo, so asking is always safe.
abstract final class MemberPhotoSize {
  static const param = 'size';
  static const thumb = 'thumb';
  static const card = 'card';

  static const thumbWidth = 240;
  static const cardWidth = 480;

  /// A variant may be up to 10% smaller than the pixels needed.
  static const tolerance = 1.1;

  /// Member photos are mostly portrait (about 2:3), which sets how wide a
  /// photo must be to cover a tall box.
  static const assumedAspect = 2 / 3;

  /// The variant for a [widthPx] x [heightPx] box drawn with a cover fit, or
  /// null when only the full photo is sharp enough.
  static String? variantFor(int widthPx, int heightPx) {
    final needed = widthPx > heightPx * assumedAspect
        ? widthPx.toDouble()
        : heightPx * assumedAspect;
    if (needed <= thumbWidth * tolerance) return thumb;
    if (needed <= cardWidth * tolerance) return card;
    return null;
  }

  /// Whether [url] is a member photo path (`.../photo`). The caller checks
  /// that the URL is on the API origin.
  static bool isMemberPhoto(String url) {
    final uri = Uri.tryParse(url);
    return uri != null && uri.path.endsWith('/photo');
  }

  /// [url] asking for the variant that covers a [widthPx] x [heightPx] box,
  /// keeping its other query parameters (`v=`). Returns [url] unchanged when
  /// it is not a member photo or the full photo is needed. Only call it for
  /// URLs on the API origin.
  static String sized(String url, int widthPx, int heightPx) {
    final variant = variantFor(widthPx, heightPx);
    final uri = Uri.tryParse(url);
    if (variant == null || uri == null || !isMemberPhoto(url)) return url;
    return uri
        .replace(
          queryParameters: {
            ...uri.queryParametersAll,
            param: [variant],
          },
        )
        .toString();
  }
}
