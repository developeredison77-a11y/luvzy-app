import 'package:flutter/animation.dart';

/// Shared motion tokens so every entrance animation feels the same.
abstract final class Motion {
  /// Length of one item's fade-and-rise entrance.
  static const entranceDuration = Duration(milliseconds: 280);

  /// Easing of the entrance.
  static const entranceCurve = Curves.easeOutCubic;

  /// How far (logical pixels) an item rises while it fades in.
  static const entranceOffset = 12.0;

  /// Delay added per item of the first batch.
  static const staggerStep = Duration(milliseconds: 40);

  /// Only the first items of a list are staggered. Later ones (next pages)
  /// start at once so loading more never feels slow.
  static const staggerMaxItems = 6;
}
