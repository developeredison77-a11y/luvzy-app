import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/media/megabytes.dart';
import 'package:luvzy_app/core/media/upload_limits.dart';
import 'package:luvzy_app/core/media/upload_limits_json.dart';

void main() {
  group('UploadLimits', () {
    test('fallback labels equal the formats the app always showed', () {
      expect(UploadLimits.fallback.imageFormatLabel, 'JPG, PNG or WebP');
      expect(UploadLimits.fallback.videoFormatLabel, 'MP4 or WebM');
      expect(UploadLimits.fallback.maxImageBytes, isNull);
    });

    test('labels drop jpeg beside jpg and heif beside heic', () {
      expect(
        UploadLimits.formatLabel([
          'jpg',
          'jpeg',
          'png',
          'webp',
          'gif',
          'heic',
          'heif',
        ]),
        'JPG, PNG, WebP, GIF or HEIC',
      );
      expect(UploadLimits.formatLabel(['jpeg']), 'JPG');
      expect(UploadLimits.formatLabel(['avif', 'png']), 'AVIF or PNG');
      expect(UploadLimits.formatLabel(const []), '');
    });

    test('extension checks are case-insensitive', () {
      expect(UploadLimits.fallback.allowsImageExtension('JPG'), isTrue);
      expect(UploadLimits.fallback.allowsImageExtension('gif'), isFalse);
      expect(UploadLimits.fallback.allowsVideoExtension('MP4'), isTrue);
    });
  });

  group('UploadLimitsJson', () {
    test('reads sizes and lists', () {
      final limits = UploadLimitsJson.fromJson({
        'max_image_bytes': 10485760,
        'max_video_bytes': '41943040',
        'max_video_seconds': 60,
        'image_types': ['image/jpeg', 'image/gif'],
        'image_extensions': ['JPG', 'gif'],
        'video_types': ['video/mp4'],
        'video_extensions': ['mp4'],
      });
      expect(limits.maxImageBytes, 10485760);
      expect(limits.maxVideoBytes, 41943040);
      expect(limits.maxVideoSeconds, 60);
      expect(limits.imageTypes, ['image/jpeg', 'image/gif']);
      expect(limits.imageExtensions, ['jpg', 'gif']);
      expect(limits.videoExtensions, ['mp4']);
    });

    test('missing or malformed input falls back', () {
      expect(UploadLimitsJson.fromJson(null), UploadLimits.fallback);
      expect(UploadLimitsJson.fromJson('x'), UploadLimits.fallback);
      final partial = UploadLimitsJson.fromJson({
        'max_image_bytes': 5,
        'image_extensions': <Object?>[],
        'video_extensions': 'mp4',
      });
      expect(partial.maxImageBytes, 5);
      expect(partial.imageExtensions, UploadLimits.fallback.imageExtensions);
      expect(partial.videoExtensions, UploadLimits.fallback.videoExtensions);
    });
  });

  test('megabytes reads like the server limits', () {
    expect(megabytes(2 * 1024 * 1024), '2 MB');
    expect(megabytes(1572864), '1.5 MB');
    expect(megabytes(10 * 1024 * 1024), '10 MB');
    expect(megabytes(40 * 1024 * 1024), '40 MB');
    // Same rounding as the server's 422 text.
    expect(megabytes(10500 * 1024), '10 MB');
    expect(megabytes(40959 * 1024), '40 MB');
    expect(megabytes(9 * 1024 * 1024 + 1024 * 1000), '10 MB');
    expect(megabytes(1280 * 1024), '1.3 MB');
    expect(megabytes(1024 * 1024 + 1), '1 MB');
  });
}
