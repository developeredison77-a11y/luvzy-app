import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Portrait-like fake photos for screenshot harnesses. In widget tests every
/// network image fails (the test binding answers HTTP 400), so cards only show
/// the member's initial and nobody can judge how a face is framed. Here
/// [FakePhotos.install] makes every image URL answer a generated portrait: a
/// tinted gradient, a hair-and-face oval in the upper-middle third, two eyes
/// and a shoulders shape. Crop, alignment and the bottom scrim over a face are
/// then visible in the images.
///
/// Call [FakePhotos.install] once from `setUpAll`, after the binding exists
/// and before the first image loads. [FakePhotos.url] gives a fixture its URL;
/// the tint follows a stable hash of the URL.
abstract final class FakePhotos {
  /// Pixel size of every generated portrait (width x height, ~4:5).
  static const width = 320;
  static const height = 400;

  static const _host = 'https://photos.test';

  /// A distinct fake photo URL for [seed] (a member id, or any number).
  static String url(int seed) => '$_host/portrait/$seed.png';

  /// Serves a generated portrait for any HTTP image request from now on.
  static void install() {
    HttpOverrides.global = _FakePhotoOverrides();
  }

  /// Lets queued photo requests finish and decode. Image decoding needs the
  /// real clock, so this runs outside fake async, then pumps the frames.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  static final _cache = <int, Uint8List>{};

  /// The PNG for [uri]: the variant comes from a stable hash of the URL.
  static Uint8List bytesFor(Uri uri) {
    final variant = _hash(uri.toString()) % _looks.length;
    return _cache.putIfAbsent(variant, () => _render(_looks[variant]));
  }

  static int _hash(String text) {
    var hash = 0x811C9DC5;
    for (final unit in text.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }
}

/// Colors of one generated portrait, as (r, g, b).
class _Look {
  const _Look({
    required this.top,
    required this.bottom,
    required this.skin,
    required this.hair,
    required this.top2,
    required this.faceX,
  });

  final List<int> top;
  final List<int> bottom;
  final List<int> skin;
  final List<int> hair;
  final List<int> top2;

  /// Horizontal face position (0..1) so the crop is judged off-centre too.
  final double faceX;
}

const _looks = <_Look>[
  _Look(
    top: [255, 168, 120],
    bottom: [150, 60, 110],
    skin: [236, 190, 160],
    hair: [50, 32, 30],
    top2: [236, 236, 244],
    faceX: .5,
  ),
  _Look(
    top: [120, 190, 255],
    bottom: [40, 60, 140],
    skin: [196, 140, 106],
    hair: [24, 20, 24],
    top2: [250, 120, 150],
    faceX: .46,
  ),
  _Look(
    top: [150, 235, 190],
    bottom: [30, 100, 90],
    skin: [244, 208, 180],
    hair: [120, 70, 36],
    top2: [60, 60, 90],
    faceX: .54,
  ),
  _Look(
    top: [220, 170, 250],
    bottom: [90, 40, 150],
    skin: [160, 108, 80],
    hair: [30, 22, 20],
    top2: [250, 220, 120],
    faceX: .5,
  ),
  _Look(
    top: [255, 226, 140],
    bottom: [190, 90, 50],
    skin: [226, 172, 138],
    hair: [70, 44, 30],
    top2: [40, 110, 170],
    faceX: .44,
  ),
  _Look(
    top: [190, 200, 220],
    bottom: [50, 56, 80],
    skin: [250, 214, 190],
    hair: [200, 160, 90],
    top2: [180, 40, 70],
    faceX: .56,
  ),
];

/// Edge coverage 0..1 of an ellipse at ([cx], [cy]) with radii ([rx], [ry]),
/// all in pixels, for the pixel centre ([x], [y]).
double _ellipse(
  double x,
  double y,
  double cx,
  double cy,
  double rx,
  double ry,
) {
  final dx = (x - cx) / rx;
  final dy = (y - cy) / ry;
  final distance = (math.sqrt(dx * dx + dy * dy) - 1) * math.min(rx, ry);
  return (0.5 - distance).clamp(0.0, 1.0);
}

List<double> _mix(List<double> base, List<int> color, double amount) => [
  base[0] + (color[0] - base[0]) * amount,
  base[1] + (color[1] - base[1]) * amount,
  base[2] + (color[2] - base[2]) * amount,
];

Uint8List _render(_Look look) {
  const w = FakePhotos.width;
  const h = FakePhotos.height;
  final face = w * look.faceX;
  final rows = BytesBuilder();
  for (var y = 0; y < h; y++) {
    rows.addByte(0); // PNG filter type "none"
    for (var x = 0; x < w; x++) {
      final px = x + 0.5;
      final py = y + 0.5;
      final t = (py / h * .8 + px / w * .2).clamp(0.0, 1.0);
      var pixel = <double>[
        look.top[0] + (look.bottom[0] - look.top[0]) * t,
        look.top[1] + (look.bottom[1] - look.top[1]) * t,
        look.top[2] + (look.bottom[2] - look.top[2]) * t,
      ];
      // Shoulders.
      pixel = _mix(
        pixel,
        look.top2,
        _ellipse(px, py, face, h * 1.02, w * .42, h * .30),
      );
      // Neck.
      final neck = _ellipse(px, py, face, h * .62, w * .075, h * .14);
      pixel = _mix(pixel, [
        (look.skin[0] * .86).round(),
        (look.skin[1] * .84).round(),
        (look.skin[2] * .84).round(),
      ], neck);
      // Hair behind and above the face.
      pixel = _mix(
        pixel,
        look.hair,
        _ellipse(px, py, face, h * .335, w * .205, h * .235),
      );
      // Face.
      final skin = _ellipse(px, py, face, h * .375, w * .165, h * .215);
      pixel = _mix(pixel, look.skin, skin);
      // Eyes and mouth give the face a direction.
      for (final dx in const [-.07, .07]) {
        pixel = _mix(pixel, const [
          38,
          28,
          30,
        ], _ellipse(px, py, face + w * dx, h * .365, w * .016, h * .012));
      }
      pixel = _mix(pixel, const [
        170,
        70,
        80,
      ], _ellipse(px, py, face, h * .455, w * .04, h * .009));
      rows
        ..addByte(pixel[0].round().clamp(0, 255))
        ..addByte(pixel[1].round().clamp(0, 255))
        ..addByte(pixel[2].round().clamp(0, 255));
    }
  }
  return _png(w, h, rows.toBytes());
}

Uint8List _png(int width, int height, Uint8List raw) {
  final out = BytesBuilder()
    ..add(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_int32(data.length))
      ..add(body)
      ..add(_int32(_crc32(body)));
  }

  chunk('IHDR', [
    ..._int32(width),
    ..._int32(height),
    8, // bit depth
    2, // colour type: RGB
    0,
    0,
    0,
  ]);
  chunk('IDAT', ZLibCodec().encode(raw));
  chunk('IEND', const []);
  return out.toBytes();
}

List<int> _int32(int value) => [
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
];

final _crcTable = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc32(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _crcTable[(c ^ b) & 0xFF] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}

class _FakePhotoOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _FakeClient();
}

class _FakeClient implements HttpClient {
  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _FakeRequest(url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeRequest(url);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeRequest implements HttpClientRequest {
  _FakeRequest(this.uri);

  @override
  final Uri uri;

  @override
  final HttpHeaders headers = _FakeHeaders();

  @override
  Future<HttpClientResponse> close() async =>
      _FakeResponse(FakePhotos.bytesFor(uri));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeHeaders implements HttpHeaders {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  _FakeResponse(this._bytes);

  final Uint8List _bytes;

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
