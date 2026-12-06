import 'package:equatable/equatable.dart';

import '../../../spotlight/domain/entities/featured_member.dart';
import '../../../spotlight/domain/entities/spotlight_booking.dart';
import '../../../spotlight/domain/entities/spotlight_settings.dart';

/// What the Home Spotlight area shows: today's featured member (for the
/// other gender), the Spotlight rules and the member's own upcoming
/// booking. Every part is null when its request failed: like the website,
/// Home then leaves that card out instead of showing an error.
class HomeSpotlight extends Equatable {
  const HomeSpotlight({
    required this.today,
    this.featured,
    this.settings,
    this.booking,
  });

  /// Today (`YYYY-MM-DD`) in the Spotlight timezone.
  final String today;
  final FeaturedMember? featured;
  final SpotlightSettings? settings;

  /// The member's confirmed booking that is today or still ahead.
  final SpotlightBooking? booking;

  /// Today is one of the booking's days.
  bool get bookingActive => booking?.dates.contains(today) ?? false;

  @override
  List<Object?> get props => [today, featured, settings, booking];
}
