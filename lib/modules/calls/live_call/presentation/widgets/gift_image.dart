import 'package:flutter/material.dart';

import '../../../../../shared/style/palette.dart';

/// A gift's picture: a public URL fetched with no auth headers, decoded no
/// larger than its square. Without a picture (most gifts start without one),
/// while it loads and when it fails, a soft gradient circle with the gift icon
/// stands in.
class GiftImage extends StatelessWidget {
  const GiftImage({required this.imageUrl, required this.size, super.key});

  final String? imageUrl;

  /// Side of the square, in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final fallback = GiftFallbackArt(size: size);
    if (url == null || url.isEmpty) return fallback;
    final side = (size * MediaQuery.devicePixelRatioOf(context)).round();
    return SizedBox.square(
      dimension: size,
      child: Image(
        // Fit inside a square of the tile size: a very tall or wide upload
        // never decodes larger than the tile, and small ones are not scaled up.
        image: ResizeImage(
          NetworkImage(url),
          width: side,
          height: side,
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.contain,
        excludeFromSemantics: true,
        // No frame yet (still loading): keep the fallback on screen.
        frameBuilder: (_, child, frame, sync) =>
            frame == null && !sync ? fallback : child,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// The picture of a gift that has none.
class GiftFallbackArt extends StatelessWidget {
  const GiftFallbackArt({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Palette.pink.withValues(alpha: .55),
            Palette.violet.withValues(alpha: .4),
            Palette.purple.withValues(alpha: .25),
          ],
        ),
        border: Border.all(color: Palette.violet.withValues(alpha: .45)),
      ),
      child: Icon(Icons.card_giftcard, size: size * .5, color: Palette.white),
    ),
  );
}
