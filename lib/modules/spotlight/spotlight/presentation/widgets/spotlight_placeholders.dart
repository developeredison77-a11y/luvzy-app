import '../../../domain/entities/spotlight_availability.dart';
import '../../../domain/entities/spotlight_settings.dart';
import '../bloc/spotlight_state.dart';
import '../format/spotlight_formats.dart';

/// Layout-only content for the Spotlight loading skeleton: the page draws its
/// real widgets with this catalog and a `PageSkeleton` paints them as bones.
/// Nothing here is ever shown as content; it gives the plans and the calendar
/// the size they have when loaded (a month of days from [now], some booked).
abstract final class SpotlightPlaceholders {
  /// The booking page of a member who can book ([girl] false) or the
  /// information page of one who cannot.
  static SpotlightLoaded loaded(DateTime now, {required bool girl}) {
    final today = DateTime(now.year, now.month, now.day);
    return SpotlightLoaded(
      catalog: SpotlightCatalog(
        settings: SpotlightSettings(
          enabled: true,
          visible: true,
          pricing: const SpotlightPricing(
            oneDay: 500,
            threeDay: 1200,
            sevenDay: 2500,
            customPerDay: 400,
          ),
          minimumDays: 1,
          maximumDays: 7,
          advanceDays: 30,
          timezone: 'Asia/Kolkata',
          cancellationPolicy: '',
          canBook: !girl,
        ),
        days: [
          SpotlightDay(
            date: isoDate(today.subtract(const Duration(days: 1))),
            status: SpotlightDayStatus.past,
          ),
          for (var i = 0; i < 30; i++)
            SpotlightDay(
              date: isoDate(DateTime(today.year, today.month, today.day + i)),
              status: i % 6 == 3
                  ? SpotlightDayStatus.reserved
                  : SpotlightDayStatus.available,
            ),
        ],
        bookings: const [],
      ),
    );
  }
}
