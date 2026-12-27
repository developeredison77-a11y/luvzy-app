import 'package:equatable/equatable.dart';

/// What the server accepts for member photo and video uploads
/// (`upload_limits` in the stories settings and photo status payloads).
/// A size the server did not state is null: the server then judges it.
class UploadLimits extends Equatable {
  const UploadLimits({
    this.maxImageBytes,
    this.maxVideoBytes,
    this.maxVideoSeconds,
    this.imageTypes = _fallbackImageTypes,
    this.imageExtensions = _fallbackImageExtensions,
    this.videoTypes = _fallbackVideoTypes,
    this.videoExtensions = _fallbackVideoExtensions,
  });

  /// For an older server that does not publish `upload_limits`: the formats
  /// the app always accepted, and no size of its own.
  static const fallback = UploadLimits();

  static const _fallbackImageTypes = ['image/jpeg', 'image/png', 'image/webp'];
  static const _fallbackImageExtensions = ['jpg', 'jpeg', 'png', 'webp'];
  static const _fallbackVideoTypes = ['video/mp4', 'video/webm'];
  static const _fallbackVideoExtensions = ['mp4', 'webm'];

  final int? maxImageBytes;
  final int? maxVideoBytes;
  final int? maxVideoSeconds;
  final List<String> imageTypes;
  final List<String> imageExtensions;
  final List<String> videoTypes;
  final List<String> videoExtensions;

  bool allowsImageExtension(String extension) =>
      imageExtensions.contains(extension.toLowerCase());

  bool allowsVideoExtension(String extension) =>
      videoExtensions.contains(extension.toLowerCase());

  /// "JPG, PNG or WebP" for the photo formats.
  String get imageFormatLabel => formatLabel(imageExtensions);

  /// "MP4 or WebM" for the video formats.
  String get videoFormatLabel => formatLabel(videoExtensions);

  /// Readable format names from file extensions: `jpeg` is dropped when
  /// `jpg` is present and `heif` when `heic` is present.
  static String formatLabel(List<String> extensions) {
    final lower = extensions.map((e) => e.toLowerCase()).toList();
    final names = <String>[];
    for (final extension in lower) {
      if (extension == 'jpeg' && lower.contains('jpg')) continue;
      if (extension == 'heif' && lower.contains('heic')) continue;
      final name = switch (extension) {
        'jpg' || 'jpeg' => 'JPG',
        'png' => 'PNG',
        'webp' => 'WebP',
        'gif' => 'GIF',
        'heic' || 'heif' => 'HEIC',
        'mp4' => 'MP4',
        'webm' => 'WebM',
        _ => extension.toUpperCase(),
      };
      if (!names.contains(name)) names.add(name);
    }
    if (names.length <= 1) return names.join();
    return '${names.sublist(0, names.length - 1).join(', ')} or ${names.last}';
  }

  @override
  List<Object?> get props => [
    maxImageBytes,
    maxVideoBytes,
    maxVideoSeconds,
    imageTypes,
    imageExtensions,
    videoTypes,
    videoExtensions,
  ];
}
