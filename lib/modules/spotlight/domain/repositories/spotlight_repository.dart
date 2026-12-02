import '../entities/featured_member.dart';
import '../entities/spotlight_availability.dart';
import '../entities/spotlight_booking.dart';
import '../entities/spotlight_quote.dart';
import '../entities/spotlight_settings.dart';

/// Featured Spotlight: rules, calendar, quotes and bookings. Coins are
/// spent by the server. Throws `Failure`.
abstract interface class SpotlightRepository {
  Future<SpotlightSettings> settings();

  /// Day statuses from [from] to [to] (`YYYY-MM-DD`, at most 365 days).
  Future<List<SpotlightDay>> availability({
    required String from,
    required String to,
  });

  Future<SpotlightQuote> quote(List<String> dates);

  /// Books [dates]. A retry with the same [idempotencyKey] never charges
  /// twice.
  Future<SpotlightBookingResult> book({
    required List<String> dates,
    required String idempotencyKey,
  });

  /// The member's bookings, newest first (first page).
  Future<List<SpotlightBooking>> bookings();

  /// Today's featured member for this viewer, or null.
  Future<FeaturedMember?> current();

  /// Fires when Spotlight data may have changed (realtime `spotlight`,
  /// `wallet`, `profile`).
  Stream<void> watchChanges();
}
