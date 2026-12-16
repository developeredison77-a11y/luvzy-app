import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api/media_auth.dart';
import '../../core/api/member_photo_size.dart';

/// A network image served by the API. The member's token is sent only when
/// [url] is on the API origin ([MediaAuth]); `/api/` URLs are re-rooted on
/// the configured host. Shows [fallback] until the headers are known, when
/// loading fails and (with [fallbackWhileLoading]) while loading.
///
/// Scrolling stays smooth:
/// - the photo is decoded only as large as needed to cover [decodeSize]
///   (else the screen) instead of at its full upload size, and never scaled
///   up, so it looks exactly as sharp as before;
/// - an image that scrolls back into view uses the headers already known, so
///   it comes straight from the image cache without a placeholder flash;
/// - a failed load is dropped from the cache, so the next showing retries;
/// - a member photo asks the server for the smaller size that covers the box
///   (`size=thumb|card`, [MemberPhotoSize]) and falls back once to the
///   original URL when that request fails.
///
/// Needs a `RepositoryProvider<MediaAuth>` above it (provided by the app).
class AuthNetworkImage extends StatefulWidget {
  const AuthNetworkImage({
    required this.url,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.fallbackWhileLoading = false,
    this.decodeSize,
    super.key,
  });

  final String url;
  final Widget fallback;
  final BoxFit fit;

  /// Which part of the image stays visible when [fit] crops it.
  final AlignmentGeometry alignment;
  final bool fallbackWhileLoading;

  /// The largest box the image is drawn in, in logical pixels, when the
  /// caller knows it (an avatar's size). Null uses the screen size, which no
  /// card, header or full-screen viewer exceeds.
  final Size? decodeSize;

  /// Decode boxes are rounded up to this step, so nearby sizes share one
  /// decoded copy in the image cache.
  static const decodeStep = 64;

  /// The decode box, in pixels, for [logical] at [devicePixelRatio].
  @visibleForTesting
  static ui.Size decodeBox(Size logical, double devicePixelRatio) {
    int step(double v) {
      final pixels = math.max(1, (v * devicePixelRatio).ceil());
      return ((pixels + decodeStep - 1) ~/ decodeStep) * decodeStep;
    }

    return ui.Size(
      step(logical.width).toDouble(),
      step(logical.height).toDouble(),
    );
  }

  /// Size-variant URLs that failed this session; their photos load the
  /// original at once instead of failing twice on every showing.
  static final _failedVariants = <String>{};

  @visibleForTesting
  static void resetFailedVariants() => _failedVariants.clear();

  @override
  State<AuthNetworkImage> createState() => _AuthNetworkImageState();
}

class _AuthNetworkImageState extends State<AuthNetworkImage> {
  String? _resolved;
  Map<String, String>? _headers;

  /// The provider last drawn, so a failure or a token change can drop its
  /// cached entry.
  ImageProvider? _provider;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(AuthNetworkImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url == widget.url) return;
    // Never show the previous member's photo while the new one resolves.
    _resolved = null;
    _headers = null;
    _start();
  }

  /// Uses the headers already known (no placeholder, no wait), then confirms
  /// them; a changed token reloads the image.
  void _start() {
    final media = context.read<MediaAuth>();
    final resolved = media.resolve(widget.url);
    final known = media.knownHeadersFor(resolved);
    if (known != null) {
      _resolved = resolved;
      _headers = known;
    }
    _confirm(media, resolved);
  }

  Future<void> _confirm(MediaAuth media, String resolved) async {
    final requested = widget.url;
    final headers = await media.headersFor(resolved);
    if (!mounted || widget.url != requested) return;
    if (_resolved == resolved && mapEquals(_headers, headers)) return;
    // A request may already have failed with the old headers (an expired
    // token); drop it so the new headers really load.
    _provider?.evict();
    setState(() {
      _resolved = resolved;
      _headers = headers;
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = _resolved;
    final headers = _headers;
    if (url == null || headers == null) return widget.fallback;
    final box = AuthNetworkImage.decodeBox(
      widget.decodeSize ?? MediaQuery.sizeOf(context),
      MediaQuery.devicePixelRatioOf(context),
    );
    // A member photo asks for the smaller server size that covers the decode
    // box (the stepped box, so the choice is stable across rebuilds).
    var requested = context.read<MediaAuth>().sized(
      url,
      box.width.toInt(),
      box.height.toInt(),
    );
    // A variant that failed this session is not asked for again.
    if (AuthNetworkImage._failedVariants.contains(requested)) {
      requested = url;
    }
    final provider = CoverResizeImage(
      NetworkImage(requested, headers: headers),
      width: box.width.toInt(),
      height: box.height.toInt(),
    );
    _provider = provider;
    return Image(
      // A fresh image state per photo and attempt: a failure of the previous
      // one must not leak into the next. Same URL, same state (gapless).
      key: ValueKey(requested),
      image: provider,
      fit: widget.fit,
      alignment: widget.alignment,
      // A rebuild with the same photo keeps the frame on screen.
      gaplessPlayback: true,
      errorBuilder: (_, error, _) {
        // Retry on the next showing (a dropped connection, a busy server).
        scheduleMicrotask(provider.evict);
        // A size variant the server answered with an error is retried as the
        // original photo. A dropped connection is not the variant's fault:
        // the next showing asks for the variant again.
        // Throttling, auth and busy-server answers would hit the original too
        // (and a second request adds to the throttle), so they only retry on
        // the next showing.
        if (requested != url &&
            error is NetworkImageLoadException &&
            !const {401, 403, 408, 429, 503}.contains(error.statusCode)) {
          scheduleMicrotask(() {
            AuthNetworkImage._failedVariants.add(requested);
            if (mounted) setState(() {});
          });
        }
        return widget.fallback;
      },
      loadingBuilder: widget.fallbackWhileLoading
          ? (context, child, progress) =>
                progress == null ? child : widget.fallback
          : null,
    );
  }
}

/// Decodes [imageProvider] at the smallest size that still covers a
/// [width] x [height] pixel box, keeping its shape and never scaling up.
/// Unlike `ResizeImage` (which fits inside the box), the result always fills
/// the box, so `BoxFit.cover` never has to enlarge it.
@immutable
class CoverResizeImage extends ImageProvider<CoverResizeImageKey> {
  const CoverResizeImage(
    this.imageProvider, {
    required this.width,
    required this.height,
  });

  final ImageProvider imageProvider;
  final int width;
  final int height;

  @override
  Future<CoverResizeImageKey> obtainKey(ImageConfiguration configuration) =>
      imageProvider
          .obtainKey(configuration)
          .then((key) => CoverResizeImageKey(key, width, height));

  @override
  ImageStreamCompleter loadImage(
    CoverResizeImageKey key,
    ImageDecoderCallback decode,
  ) {
    Future<ui.Codec> cover(
      ui.ImmutableBuffer buffer, {
      ui.TargetImageSizeCallback? getTargetSize,
    }) => decode(
      buffer,
      getTargetSize: (intrinsicWidth, intrinsicHeight) {
        final scale = math.min(
          1.0,
          math.max(width / intrinsicWidth, height / intrinsicHeight),
        );
        return ui.TargetImageSize(
          width: math.max(1, (intrinsicWidth * scale).round()),
          height: math.max(1, (intrinsicHeight * scale).round()),
        );
      },
    );
    return imageProvider.loadImage(key.providerKey, cover);
  }

  /// The same image (headers included: `NetworkImage ==` ignores them) at
  /// the same box, so a rebuild keeps the current image stream instead of
  /// resolving again, and a failed load is not retried on every rebuild.
  @override
  bool operator ==(Object other) =>
      other is CoverResizeImage &&
      other.imageProvider == imageProvider &&
      mapEquals(_headersOf(other.imageProvider), _headersOf(imageProvider)) &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(imageProvider, width, height);

  static Map<String, String>? _headersOf(ImageProvider provider) =>
      provider is NetworkImage ? provider.headers : null;

  @override
  String toString() =>
      'CoverResizeImage($imageProvider, width: $width, height: $height)';
}

/// The cache key of a [CoverResizeImage]: the wrapped image and the box.
@immutable
class CoverResizeImageKey {
  const CoverResizeImageKey(this.providerKey, this.width, this.height);

  final Object providerKey;
  final int width;
  final int height;

  @override
  bool operator ==(Object other) =>
      other is CoverResizeImageKey &&
      other.providerKey == providerKey &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(providerKey, width, height);
}
