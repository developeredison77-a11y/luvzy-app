import '../utils/json_read.dart';
import 'upload_limits.dart';

/// Reads the `upload_limits` object the server publishes. Anything missing
/// or malformed keeps today's behaviour (the fallback lists, no own size).
abstract final class UploadLimitsJson {
  static UploadLimits fromJson(Object? json) {
    if (json is! Map) return UploadLimits.fallback;
    final map = asMap(json);
    List<String> list(String key, List<String> fallback) {
      final raw = map[key];
      if (raw is! List) return fallback;
      final values = raw
          .map((e) => '$e'.trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toList();
      return values.isEmpty ? fallback : values;
    }

    const base = UploadLimits.fallback;
    return UploadLimits(
      maxImageBytes: asIntOrNull(map['max_image_bytes']),
      maxVideoBytes: asIntOrNull(map['max_video_bytes']),
      maxVideoSeconds: asIntOrNull(map['max_video_seconds']),
      imageTypes: list('image_types', base.imageTypes),
      imageExtensions: list('image_extensions', base.imageExtensions),
      videoTypes: list('video_types', base.videoTypes),
      videoExtensions: list('video_extensions', base.videoExtensions),
    );
  }
}
