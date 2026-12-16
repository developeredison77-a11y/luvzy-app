import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/shared/widgets/auth_network_image.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../helpers/pump_app.dart';

CoverResizeImage _resize(WidgetTester tester) =>
    tester.widget<Image>(find.byType(Image)).image as CoverResizeImage;

/// The network request behind the shown [Image] (it is wrapped in a
/// [CoverResizeImage] that decodes it just large enough for its box).
NetworkImage _network(WidgetTester tester) =>
    _resize(tester).imageProvider as NetworkImage;

(int, int) _decodeBox(WidgetTester tester) {
  final resize = _resize(tester);
  return (resize.width, resize.height);
}

Future<Map<String, String>> _imageHeaders(
  WidgetTester tester,
  Widget child,
) async {
  await pumpApp(
    tester,
    SizedBox(width: 80, height: 80, child: child),
    mediaAuth: testMediaAuth(token: 'tok'),
  );
  await tester.pump();
  await tester.pump();
  return _network(tester).headers ?? const {};
}

void main() {
  setUp(() {
    AuthNetworkImage.resetFailedVariants();
    // Earlier tests may have left the same photo in the image cache.
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
  });

  const apiPhoto = 'https://api.test/api/v1/home/profiles/9/photo';
  const foreignPhoto = 'https://cdn.example.com/a.png';

  testWidgets('MemberAvatar sends the token to the API host only', (
    tester,
  ) async {
    expect(
      await _imageHeaders(
        tester,
        const MemberAvatar(name: 'A', photoUrl: apiPhoto),
      ),
      containsPair('authorization', 'Bearer tok'),
    );
    expect(
      await _imageHeaders(
        tester,
        const MemberAvatar(name: 'A', photoUrl: foreignPhoto),
      ),
      isEmpty,
    );
  });

  testWidgets('MemberPhoto sends the token to the API host only', (
    tester,
  ) async {
    expect(
      await _imageHeaders(
        tester,
        const MemberPhoto(name: 'A', photoUrl: apiPhoto),
      ),
      containsPair('authorization', 'Bearer tok'),
    );
    expect(
      await _imageHeaders(
        tester,
        const MemberPhoto(name: 'A', photoUrl: foreignPhoto),
      ),
      isEmpty,
    );
  });

  testWidgets(
    'MemberAvatar loads the new versioned URL when an approved photo replaces the old one',
    (tester) async {
      const v1 = '$apiPhoto?v=aaaaaaaaaaaa';
      const v2 = '$apiPhoto?v=bbbbbbbbbbbb';
      final photoUrl = ValueNotifier<String>(v1);
      addTearDown(photoUrl.dispose);

      await pumpApp(
        tester,
        SizedBox(
          width: 80,
          height: 80,
          child: ValueListenableBuilder<String>(
            valueListenable: photoUrl,
            builder: (_, url, _) => MemberAvatar(name: 'A', photoUrl: url),
          ),
        ),
        mediaAuth: testMediaAuth(token: 'tok'),
      );
      await tester.pump();
      await tester.pump();
      String shownUrl() => _network(tester).url;
      expect(shownUrl(), '$v1&size=thumb');

      // The realtime refresh delivers the approved picture's new URL.
      photoUrl.value = v2;
      await tester.pump();
      expect(shownUrl(), '$v2&size=thumb');
    },
  );

  testWidgets('photos are decoded near their drawn size, not at full upload '
      'size', (tester) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(720, 1600);
    addTearDown(tester.view.reset);
    // An avatar covers its own square (48 dp at 2x = 96, stepped to 128).
    await _imageHeaders(
      tester,
      const MemberAvatar(name: 'A', photoUrl: apiPhoto, size: 48),
    );
    expect(_decodeBox(tester), (128, 128));
    // A card photo covers its own box (80 dp at 2x = 160, stepped to 192).
    await _imageHeaders(
      tester,
      const MemberPhoto(name: 'A', photoUrl: apiPhoto),
    );
    expect(_decodeBox(tester), (192, 192));
    // With an unbounded height it covers at most the screen's height.
    await pumpApp(
      tester,
      const SingleChildScrollView(
        child: SizedBox(
          width: 100,
          child: UnconstrainedBox(
            constrainedAxis: Axis.horizontal,
            child: MemberPhoto(name: 'A', photoUrl: apiPhoto),
          ),
        ),
      ),
      mediaAuth: testMediaAuth(token: 'tok'),
    );
    await tester.pump();
    await tester.pump();
    expect(_decodeBox(tester), (256, 1600));
  });

  group('server size variants', () {
    // The phone the sizes were chosen for: 720x1600 at 2x.
    void phone(WidgetTester tester) {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(720, 1600);
      addTearDown(tester.view.reset);
    }

    testWidgets('a 50 dp avatar asks for the thumb size', (tester) async {
      phone(tester);
      await _imageHeaders(
        tester,
        const MemberAvatar(name: 'A', photoUrl: apiPhoto, size: 50),
      );
      expect(_network(tester).url, '$apiPhoto?size=thumb');
    });

    testWidgets('a 2-column card photo asks for the card size', (tester) async {
      phone(tester);
      await pumpApp(
        tester,
        const Center(
          child: SizedBox(
            width: 158,
            height: 210,
            child: MemberPhoto(name: 'A', photoUrl: apiPhoto),
          ),
        ),
        mediaAuth: testMediaAuth(token: 'tok'),
      );
      await tester.pump();
      await tester.pump();
      expect(_network(tester).url, '$apiPhoto?size=card');
    });

    testWidgets('a large box and other URLs keep the original', (tester) async {
      phone(tester);
      Future<String> shown(
        Widget child, {
        double w = 360,
        double h = 500,
      }) async {
        await pumpApp(
          tester,
          Center(
            child: SizedBox(width: w, height: h, child: child),
          ),
          mediaAuth: testMediaAuth(token: 'tok'),
        );
        await tester.pump();
        await tester.pump();
        return _network(tester).url;
      }

      expect(
        await shown(const MemberPhoto(name: 'A', photoUrl: apiPhoto)),
        apiPhoto,
      );
      expect(
        await shown(
          const MemberPhoto(name: 'A', photoUrl: foreignPhoto),
          w: 50,
          h: 50,
        ),
        foreignPhoto,
      );
    });

    testWidgets(
      'a failed photo does not make the next photo skip its variant',
      (tester) async {
        phone(tester);
        const a = '$apiPhoto?v=aaa';
        const b = '$apiPhoto?v=bbb';
        final photoUrl = ValueNotifier<String>(a);
        addTearDown(photoUrl.dispose);
        final client = _ServerErrorHttpClient();
        debugNetworkImageHttpClientProvider = () => client;
        try {
          await pumpApp(
            tester,
            SizedBox(
              width: 50,
              height: 50,
              child: ValueListenableBuilder<String>(
                valueListenable: photoUrl,
                builder: (_, url, _) => MemberAvatar(name: 'A', photoUrl: url),
              ),
            ),
            mediaAuth: testMediaAuth(token: 'tok'),
          );
          for (var i = 0; i < 5; i++) {
            await tester.pump();
          }
          expect(client.urls, ['$a&size=thumb', a]);
          photoUrl.value = b;
          for (var i = 0; i < 5; i++) {
            await tester.pump();
          }
          expect(client.urls.skip(2), ['$b&size=thumb', b]);
        } finally {
          debugNetworkImageHttpClientProvider = null;
        }
      },
    );

    testWidgets('a throttled variant is not swapped for the original', (
      tester,
    ) async {
      phone(tester);
      final client = _ServerErrorHttpClient(429);
      debugNetworkImageHttpClientProvider = () => client;
      try {
        await pumpApp(
          tester,
          const SizedBox(
            width: 50,
            height: 50,
            child: MemberAvatar(name: 'A', photoUrl: '$apiPhoto?v=abc'),
          ),
          mediaAuth: testMediaAuth(token: 'tok'),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump();
        }
        // The original would be throttled too; the next showing retries.
        expect(client.urls, ['$apiPhoto?v=abc&size=thumb']);
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });

    testWidgets('a failed variant falls back once to the original photo', (
      tester,
    ) async {
      phone(tester);
      final client = _ServerErrorHttpClient();
      debugNetworkImageHttpClientProvider = () => client;
      try {
        await pumpApp(
          tester,
          const SizedBox(
            width: 50,
            height: 50,
            child: MemberAvatar(name: 'A', photoUrl: '$apiPhoto?v=abc'),
          ),
          mediaAuth: testMediaAuth(token: 'tok'),
        );
        for (var i = 0; i < 5; i++) {
          await tester.pump();
        }
        expect(client.urls, ['$apiPhoto?v=abc&size=thumb', '$apiPhoto?v=abc']);
      } finally {
        debugNetworkImageHttpClientProvider = null;
      }
    });
  });

  test('decode boxes are stepped to whole pixels', () {
    expect(
      AuthNetworkImage.decodeBox(const Size(40, 40), 3),
      const Size(128, 128),
    );
    expect(
      AuthNetworkImage.decodeBox(const Size(65, 10), 1),
      const Size(128, 64),
    );
  });

  test('the decode covers the box (never smaller), keeps the shape and never '
      'scales up', () async {
    Future<(int, int)> decoded(int boxW, int boxH, int imgW, int imgH) async {
      late (int, int) size;
      final provider = CoverResizeImage(
        const _FakeImage(),
        width: boxW,
        height: boxH,
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);
      provider.loadImage(key, (
        buffer, {
        TargetImageSizeCallback? getTargetSize,
      }) async {
        final target = getTargetSize!(imgW, imgH);
        size = (target.width!, target.height!);
        throw StateError('size checked');
      });
      await Future<void>.delayed(Duration.zero);
      return size;
    }

    // A 3000 x 4000 portrait in a tall full-screen box: as tall as the box.
    expect(await decoded(1080, 2400, 3000, 4000), (1800, 2400));
    // A landscape photo in a square avatar: as tall as the square.
    expect(await decoded(144, 144, 4000, 3000), (192, 144));
    // A small photo is never enlarged.
    expect(await decoded(1080, 2400, 400, 300), (400, 300));
  });

  testWidgets('a photo that failed to load is retried the next time it is '
      'shown', (tester) async {
    await _imageHeaders(
      tester,
      const MemberAvatar(name: 'A', photoUrl: apiPhoto),
    );
    final provider = _resize(tester);
    // The test HTTP client answers 400: let the load fail for real.
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pump();
    final key = await provider.obtainKey(ImageConfiguration.empty);
    expect(
      PaintingBinding.instance.imageCache.statusForKey(key).untracked,
      isTrue,
      reason: 'the failed load is no longer cached, so it will retry',
    );
  });

  testWidgets('a failed photo is not requested again on every rebuild of its '
      'parent', (tester) async {
    final tick = ValueNotifier<int>(0);
    addTearDown(tick.dispose);
    final client = _OfflineHttpClient();
    debugNetworkImageHttpClientProvider = () => client;
    // Reset in the body: the painting-variable check runs before tear-downs.
    try {
      await pumpApp(
        tester,
        SizedBox(
          width: 80,
          height: 80,
          child: ValueListenableBuilder<int>(
            valueListenable: tick,
            // A new (non-const) widget each tick, like a parent that rebuilds
            // every second (a call timer).
            // ignore: prefer_const_constructors
            builder: (_, _, _) => MemberAvatar(name: 'A', photoUrl: apiPhoto),
          ),
        ),
        mediaAuth: testMediaAuth(token: 'tok'),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump();
      }
      // No network: the size variant failed once and is not swapped for the
      // original (the connection, not the variant, was at fault).
      expect(client.urls, ['$apiPhoto?size=thumb']);
      for (var i = 1; i <= 3; i++) {
        tick.value = i;
        await tester.pump();
        await tester.pump();
      }
      expect(
        client.requests,
        1,
        reason: 'a rebuild with the same photo starts no new request',
      );
    } finally {
      debugNetworkImageHttpClientProvider = null;
    }
  });

  testWidgets('an image shown again uses the known headers at once: no '
      'placeholder frame', (tester) async {
    final media = testMediaAuth(token: 'tok');
    Future<void> show(bool visible) => pumpApp(
      tester,
      SizedBox(
        width: 80,
        height: 80,
        child: visible
            ? const MemberAvatar(name: 'A', photoUrl: apiPhoto)
            : const SizedBox(),
      ),
      mediaAuth: media,
    );
    await show(true);
    await tester.pump();
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    // Scrolled away (the widget is disposed), then back: the very first frame
    // already draws the image.
    await show(false);
    await show(true);
    expect(find.byType(Image), findsOneWidget);
    expect(
      _network(tester).headers,
      containsPair('authorization', 'Bearer tok'),
    );
  });
}

/// An HTTP client with no network: it counts the image requests and fails
/// each one at once.
class _OfflineHttpClient extends Fake implements HttpClient {
  int requests = 0;
  final urls = <String>[];

  @override
  Future<HttpClientRequest> getUrl(Uri url) {
    requests++;
    urls.add(url.toString());
    return Future.error(const SocketException('offline'));
  }
}

/// An image provider for checking the decode size: its loader hands the
/// decode callback straight through without any bytes.
class _FakeImage extends ImageProvider<_FakeImage> {
  const _FakeImage();

  @override
  Future<_FakeImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_FakeImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        ImmutableBuffer.fromUint8List(Uint8List(1)).then(
          (buffer) => decode(
            buffer,
          ).then<ImageInfo>((_) => throw StateError('unreachable')),
        ),
      );
}

/// An HTTP client whose server answers every image request with 404, like a
/// server that knows the size variant but cannot produce it.
class _ServerErrorHttpClient extends Fake implements HttpClient {
  _ServerErrorHttpClient([this.status = 404]);

  final int status;
  int requests = 0;
  final urls = <String>[];

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    requests++;
    urls.add(url.toString());
    return _ErrorRequest(status);
  }
}

class _ErrorRequest extends Fake implements HttpClientRequest {
  _ErrorRequest(this.status);

  final int status;

  @override
  final HttpHeaders headers = _NoHeaders();

  @override
  Future<HttpClientResponse> close() async => _ErrorResponse(status);
}

class _NoHeaders extends Fake implements HttpHeaders {
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
}

class _ErrorResponse extends Fake implements HttpClientResponse {
  _ErrorResponse(this.statusCode);

  @override
  final int statusCode;

  @override
  Future<E> drain<E>([E? futureValue]) async => futureValue as E;
}
