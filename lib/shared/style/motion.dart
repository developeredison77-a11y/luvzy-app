import 'package:flutter/animation.dart';

/// Shared motion tokens so every entrance animation feels the same.
abstract final class Motion {
  /// Length of one item's fade-and-rise entrance.
  static const entranceDuration = Duration(milliseconds: 280);

  /// Easing of the entrance.
  static const entranceCurve = Curves.easeOutCubic;

  /// How far (logical pixels) an item rises while it fades in.
  static const entranceOffset = 12.0;

  /// Delay added per item that appears in the same frame (a first screen, a
  /// new row scrolled in).
  static const staggerStep = Duration(milliseconds: 40);

  /// Items that appear together are staggered up to this many steps; the rest
  /// share the last delay, so a full first screen never feels slow.
  static const staggerMaxItems = 6;

  /// Above this fling speed (logical pixels per second) items appear without
  /// an entrance: the eye cannot follow it, and fading cards would look like
  /// gaps while the list flies past.
  static const entranceSkipVelocity = 2500.0;
}
