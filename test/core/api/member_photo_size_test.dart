import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/api/member_photo_size.dart';
import 'package:luvzy_app/core/config/app_env.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/core/memory_token_store.dart';

void main() {
  const photo = 'https://api.test/api/v1/home/profiles/9/photo';

  group('variantFor', () {
    test('thumb up to 240 px plus 10%', () {
      expect(MemberPhotoSize.variantFor(128, 128), 'thumb');
      expect(MemberPhotoSize.variantFor(264, 100), 'thumb');
      // 396 px tall at 2:3 needs 264 px.
      expect(MemberPhotoSize.variantFor(100, 396), 'thumb');
    });

    test('card above that, up to 480 px plus 10%', () {
      expect(MemberPhotoSize.variantFor(265, 100), 'card');
      expect(MemberPhotoSize.variantFor(320, 448), 'card');
      expect(MemberPhotoSize.variantFor(528, 100), 'card');
      // 792 px tall at 2:3 needs 528 px.
      expect(MemberPhotoSize.variantFor(100, 792), 'card');
    });

    test('the full photo above that', () {
      expect(MemberPhotoSize.variantFor(529, 100), isNull);
      expect(MemberPhotoSize.variantFor(100, 794), isNull);
      expect(MemberPhotoSize.variantFor(1080, 2400), isNull);
    });
  });

  group('sized', () {
    test('adds size to a plain photo URL', () {
      expect(MemberPhotoSize.sized(photo, 128, 128), '$photo?size=thumb');
      expect(MemberPhotoSize.sized(photo, 320, 448), '$photo?size=card');
    });

    test('keeps existing query parameters and replaces size', () {
      expect(
        MemberPhotoSize.sized('$photo?v=abc', 128, 128),
        '$photo?v=abc&size=thumb',
      );
      expect(
        MemberPhotoSize.sized('$photo?size=card&v=abc', 128, 128),
        '$photo?size=thumb&v=abc',
      );
    });

    test('leaves the URL alone when the full photo is needed', () {
      expect(MemberPhotoSize.sized('$photo?v=abc', 1080, 2400), '$photo?v=abc');
    });

    test('leaves non-photo paths untouched', () {
      const story = 'https://api.test/api/v1/home/stories/3/media';
      expect(MemberPhotoSize.sized(story, 128, 128), story);
      const upload = 'https://api.test/storage/uploads/a.png';
      expect(MemberPhotoSize.sized(upload, 128, 128), upload);
    });
  });

  group('MediaAuth.sized', () {
    setUp(() => ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase)));

    MediaAuth media() {
      final client = testClient(FakeHttpAdapter(), tokens: MemoryTokenStore());
      addTearDown(client.dispose);
      return MediaAuth(client);
    }

    test('rewrites member photos on the API host only', () {
      final auth = media();
      expect(auth.sized(photo, 128, 128), '$photo?size=thumb');
      const foreign = 'https://cdn.example.com/x/photo';
      expect(auth.sized(foreign, 128, 128), foreign);
      const data = 'data:image/png;base64,AAAA';
      expect(auth.sized(data, 128, 128), data);
      const file = 'file:///tmp/photo';
      expect(auth.sized(file, 128, 128), file);
    });
  });
}
