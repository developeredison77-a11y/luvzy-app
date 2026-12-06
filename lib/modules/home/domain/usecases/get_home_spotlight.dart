import '../../../../core/errors/failure.dart';
import '../../../spotlight/domain/entities/featured_member.dart';
import '../../../spotlight/domain/entities/spotlight_availability.dart';
import '../../../spotlight/domain/entities/spotlight_booking.dart';
import '../../../spotlight/domain/entities/spotlight_settings.dart';
import '../../../spotlight/domain/usecases/get_current_spotlight.dart';
import '../../../spotlight/domain/usecases/get_spotlight_availability.dart';
import '../../../spotlight/domain/usecases/get_spotlight_bookings.dart';
import '../../../spotlight/domain/usecases/get_spotlight_settings.dart';
import '../entities/home_spotlight.dart';

/// Reads today's featured member, the Spotlight rules and the member's
/// booking together. A part that fails is left out (null), never thrown.
class GetHomeSpotlight {
  GetHomeSpotlight({
    required GetCurrentSpotlight current,
    required GetSpotlightSettings settings,
    required GetSpotlightBookings bookings,
    required GetSpotlightAvailability availability,
    DateTime Function()? now,
  }) : _current = current,
       _settings = settings,
       _bookings = bookings,
       _availability = availability,
       _now = now ?? DateTime.now;

  final GetCurrentSpotlight _current;
  final GetSpotlightSettings _settings;
  final GetSpotlightBookings _bookings;
  final GetSpotlightAvailability _availability;
  final DateTime Function() _now;

  Future<HomeSpotlight> call() async {
    final results = await Future.wait<Object?>([
      _orNull<FeaturedMember?>(_current.call),
      _orNull<SpotlightSettings>(_settings.call),
      _orNull<List<SpotlightBooking>>(_bookings.call),
    ]);
    final featured = results[0] as FeaturedMember?;
    final settings = results[1] as SpotlightSettings?;
    final bookings = results[2] as List<SpotlightBooking>?;
    final utcToday = _isoDate(_now().toUtc());
    final yesterday = _isoDate(
      _now().toUtc().subtract(const Duration(days: 1)),
    );
    // A booking could still be ahead in any timezone from yesterday (UTC).
    final upcoming = bookings
        ?.where(
          (b) =>
              b.status == SpotlightBookingStatus.confirmed &&
              b.dates.any((date) => date.compareTo(yesterday) >= 0),
        )
        .toList();
    var today = utcToday;
    if (upcoming != null && upcoming.isNotEmpty) {
      today = await _serverToday(yesterday) ?? utcToday;
    }
    final booking = upcoming
        ?.where((b) => b.dates.any((date) => date.compareTo(today) >= 0))
        .firstOrNull;
    return HomeSpotlight(
      today: today,
      featured: featured,
      settings: settings,
      booking: booking,
    );
  }

  /// Today in the Spotlight timezone: the first day the server does not call
  /// past (the calendar starts yesterday UTC).
  Future<String?> _serverToday(String from) async {
    final start = DateTime.parse('${from}T00:00:00Z');
    final to = _isoDate(start.add(const Duration(days: 4)));
    final days = await _orNull<List<SpotlightDay>>(
      () => _availability(from: from, to: to),
    );
    if (days == null) return null;
    for (final day in days) {
      if (day.status != SpotlightDayStatus.past) return day.date;
    }
    return null;
  }

  static Future<T?> _orNull<T>(Future<T> Function() read) async {
    try {
      return await read();
    } on Failure {
      return null;
    }
  }

  static String _isoDate(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';
}
