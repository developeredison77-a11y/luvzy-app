import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/spotlight_availability.dart';
import '../../../domain/entities/spotlight_booking.dart';
import '../../../domain/entities/spotlight_quote.dart';
import '../../../domain/entities/spotlight_settings.dart';
import '../format/spotlight_formats.dart';

/// What the server told the page: rules, calendar, bookings, balance.
class SpotlightCatalog extends Equatable {
  const SpotlightCatalog({
    required this.settings,
    required this.days,
    required this.bookings,
    this.balance,
    this.coinTopUp = false,
  });

  final SpotlightSettings settings;

  /// The calendar window; empty for members who cannot book.
  final List<SpotlightDay> days;
  final List<SpotlightBooking> bookings;

  /// The member's coin balance (the server's), or null when unknown.
  final int? balance;

  /// Coins can be bought in the app (the checkout lock is open and the
  /// server accepts payments).
  final bool coinTopUp;

  /// Today in the Spotlight timezone: the first day the server does not
  /// call past. Null while the calendar is empty.
  String? get today {
    for (final day in days) {
      if (day.status != SpotlightDayStatus.past) return day.date;
    }
    return null;
  }

  /// The last day inside the booking window.
  String? get lastDate {
    for (final day in days.reversed) {
      if (day.status != SpotlightDayStatus.outsideWindow) return day.date;
    }
    return null;
  }

  /// The earliest [length] free days in a row (the server prices a run of
  /// 3 or 7 days as a package), or null when there is no such run.
  List<String>? firstRun(int length) {
    if (length < 1) return null;
    final run = <String>[];
    DateTime? previous;
    for (final day in days) {
      final date = parseCalendarDate(day.date);
      final follows =
          previous != null &&
          date != null &&
          date.difference(previous).inDays == 1;
      if (!day.bookable || date == null) {
        run.clear();
        previous = null;
        continue;
      }
      if (!follows) run.clear();
      run.add(day.date);
      previous = date;
      if (run.length == length) return List.unmodifiable(run);
    }
    return null;
  }

  SpotlightDay? dayOf(String date) {
    for (final day in days) {
      if (day.date == date) return day;
    }
    return null;
  }

  @override
  List<Object?> get props => [settings, days, bookings, balance, coinTopUp];
}

/// The price of the chosen dates.
sealed class QuoteStatus extends Equatable {
  const QuoteStatus();

  @override
  List<Object?> get props => [];
}

final class QuoteNone extends QuoteStatus {
  const QuoteNone();
}

final class QuoteLoading extends QuoteStatus {
  const QuoteLoading();
}

final class QuoteReady extends QuoteStatus {
  const QuoteReady(this.quote);

  final SpotlightQuote quote;

  @override
  List<Object?> get props => [quote];
}

final class QuoteFailed extends QuoteStatus {
  const QuoteFailed(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// The member's choice: dates (sorted `YYYY-MM-DD`) and their quote.
class SpotlightDraft extends Equatable {
  const SpotlightDraft({
    this.dates = const [],
    this.quote = const QuoteNone(),
    this.limitReached = false,
  });

  final List<String> dates;
  final QuoteStatus quote;

  /// A tap was ignored because the maximum number of days is chosen.
  final bool limitReached;

  @override
  List<Object?> get props => [dates, quote, limitReached];
}

/// The booking request's progress.
class SpotlightSubmission extends Equatable {
  const SpotlightSubmission({this.sending = false, this.failure, this.booked});

  /// Nothing sent.
  const SpotlightSubmission.idle() : this();

  /// A booking is being sent: the button stays disabled.
  final bool sending;

  /// The server's refusal (402 not enough coins, 422 dates taken, 429 too
  /// many requests...).
  final Failure? failure;

  /// The booking that was just made (the page shows the server's message).
  final SpotlightBookingResult? booked;

  @override
  List<Object?> get props => [sending, failure, booked];
}

sealed class SpotlightState extends Equatable {
  const SpotlightState();

  @override
  List<Object?> get props => [];
}

final class SpotlightInitial extends SpotlightState {
  const SpotlightInitial();
}

final class SpotlightLoading extends SpotlightState {
  const SpotlightLoading();
}

final class SpotlightFailure extends SpotlightState {
  const SpotlightFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

final class SpotlightLoaded extends SpotlightState {
  const SpotlightLoaded({
    required this.catalog,
    this.draft = const SpotlightDraft(),
    this.submission = const SpotlightSubmission.idle(),
  });

  final SpotlightCatalog catalog;
  final SpotlightDraft draft;
  final SpotlightSubmission submission;

  @override
  List<Object?> get props => [catalog, draft, submission];
}
