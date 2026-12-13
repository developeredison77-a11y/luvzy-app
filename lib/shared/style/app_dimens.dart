import 'glass.dart';

/// Shared spacing and radii.
abstract final class AppDimens {
  static const radius = 22.0;
  static const fieldRadius = Glass.fieldRadius;
  static const buttonRadius = 16.0;
  static const pagePadding = 20.0;
  static const cardPadding = 18.0;

  /// Smallest comfortable tap target.
  static const minTapTarget = 48.0;

  /// Pages stop growing wider than this on tablets.
  static const maxContentWidth = 720.0;
}
