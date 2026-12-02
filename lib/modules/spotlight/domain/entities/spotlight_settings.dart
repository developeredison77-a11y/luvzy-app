import 'package:equatable/equatable.dart';

/// Coin prices of a Spotlight, as the server's settings list them.
class SpotlightPricing extends Equatable {
  const SpotlightPricing({
    required this.oneDay,
    required this.threeDay,
    required this.sevenDay,
    required this.customPerDay,
  });

  final int oneDay;
  final int threeDay;
  final int sevenDay;
  final int customPerDay;

  @override
  List<Object?> get props => [oneDay, threeDay, sevenDay, customPerDay];
}

/// The Spotlight rules (`GET /spotlight`): all the server's.
class SpotlightSettings extends Equatable {
  const SpotlightSettings({
    required this.enabled,
    required this.visible,
    required this.pricing,
    required this.minimumDays,
    required this.maximumDays,
    required this.advanceDays,
    required this.timezone,
    required this.cancellationPolicy,
    required this.canBook,
  });

  /// New bookings are accepted.
  final bool enabled;

  /// The booking calendar is shown.
  final bool visible;
  final SpotlightPricing pricing;
  final int minimumDays;
  final int maximumDays;

  /// How many days ahead a Spotlight can be booked.
  final int advanceDays;
  final String timezone;

  /// The server's text.
  final String cancellationPolicy;

  /// False for girls: the LUVZY team picks the featured girls.
  final bool canBook;

  @override
  List<Object?> get props => [
    enabled,
    visible,
    pricing,
    minimumDays,
    maximumDays,
    advanceDays,
    timezone,
    cancellationPolicy,
    canBook,
  ];
}
