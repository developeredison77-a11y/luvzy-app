import '../../../../core/api/api_support.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/featured_member.dart';
import '../../domain/entities/spotlight_availability.dart';
import '../../domain/entities/spotlight_booking.dart';
import '../../domain/entities/spotlight_quote.dart';
import '../../domain/entities/spotlight_settings.dart';

class SpotlightSettingsModel extends SpotlightSettings {
  const SpotlightSettingsModel({
    required super.enabled,
    required super.visible,
    required super.pricing,
    required super.minimumDays,
    required super.maximumDays,
    required super.advanceDays,
    required super.timezone,
    required super.cancellationPolicy,
    required super.canBook,
  });

  factory SpotlightSettingsModel.fromJson(Map<String, Object?> json) {
    final pricing = asMap(json['pricing']);
    return SpotlightSettingsModel(
      enabled: asBool(json['enabled']),
      visible: asBool(json['visible']),
      pricing: SpotlightPricing(
        oneDay: asInt(pricing['one_day']),
        threeDay: asInt(pricing['three_day']),
        sevenDay: asInt(pricing['seven_day']),
        customPerDay: asInt(pricing['custom_per_day']),
      ),
      minimumDays: asInt(json['minimum_days'], 1),
      maximumDays: asInt(json['maximum_days'], 1),
      advanceDays: asInt(json['advance_days']),
      timezone: asString(json['timezone'], 'UTC'),
      cancellationPolicy: asString(json['cancellation_policy']),
      // An older API without the flag lets the server refuse a booking.
      canBook: json['can_book'] != false,
    );
  }
}

/// `booked_by` of a reserved day; anything malformed is ignored.
SpotlightBooker? _booker(Object? raw) {
  if (raw is! Map) return null;
  final map = asMap(raw);
  final name = asStringOrNull(map['name'])?.trim();
  if (name == null || name.isEmpty) return null;
  return SpotlightBooker(name: name, isYou: map['is_you'] == true);
}

class SpotlightDayModel extends SpotlightDay {
  const SpotlightDayModel({
    required super.date,
    required super.status,
    super.bookedBy,
  });

  factory SpotlightDayModel.fromJson(Object? json) {
    final map = asMap(json);
    return SpotlightDayModel(
      date: asString(map['date']),
      status: switch (asString(map['status'])) {
        'available' => SpotlightDayStatus.available,
        'reserved' => SpotlightDayStatus.reserved,
        'blocked' => SpotlightDayStatus.blocked,
        'past' => SpotlightDayStatus.past,
        'outside_window' => SpotlightDayStatus.outsideWindow,
        _ => SpotlightDayStatus.other,
      },
      bookedBy: _booker(map['booked_by']),
    );
  }
}

List<String> _dates(Object? raw) => [
  for (final date in asList(raw))
    if (asStringOrNull(date) case final value?) value,
];

class SpotlightQuoteModel extends SpotlightQuote {
  const SpotlightQuoteModel({
    required super.dates,
    required super.dayCount,
    required super.packageCode,
    required super.coins,
    required super.dailyRate,
    required super.discountCoins,
    required super.balance,
    required super.missingCoins,
    required super.remainingBalance,
  });

  factory SpotlightQuoteModel.fromJson(Map<String, Object?> json) =>
      SpotlightQuoteModel(
        dates: _dates(json['dates']),
        dayCount: asInt(json['day_count']),
        packageCode: asString(json['package']),
        coins: asInt(json['coins']),
        dailyRate: asInt(json['daily_rate']),
        discountCoins: asInt(json['discount_coins']),
        balance: asInt(json['balance']),
        missingCoins: asInt(json['missing_coins']),
        remainingBalance: asInt(json['remaining_balance']),
      );
}

class SpotlightBookingModel extends SpotlightBooking {
  const SpotlightBookingModel({
    required super.reference,
    required super.dates,
    required super.dayCount,
    required super.packageCode,
    required super.coinsCharged,
    required super.status,
    required super.paymentStatus,
    super.createdAt,
  });

  factory SpotlightBookingModel.fromJson(Object? json) {
    final map = asMap(json);
    return SpotlightBookingModel(
      reference: asString(map['reference']),
      dates: _dates(map['dates']),
      dayCount: asInt(map['day_count']),
      packageCode: asString(map['package']),
      coinsCharged: asInt(map['coins_charged']),
      status: switch (asString(map['status'])) {
        'confirmed' => SpotlightBookingStatus.confirmed,
        'cancelled' => SpotlightBookingStatus.cancelled,
        _ => SpotlightBookingStatus.other,
      },
      paymentStatus: switch (asString(map['payment_status'])) {
        'paid' => SpotlightPaymentStatus.paid,
        'refunded' => SpotlightPaymentStatus.refunded,
        'complimentary' => SpotlightPaymentStatus.complimentary,
        _ => SpotlightPaymentStatus.other,
      },
      createdAt: asDate(map['created_at']),
    );
  }
}

class FeaturedMemberModel extends FeaturedMember {
  const FeaturedMemberModel({
    required super.id,
    required super.bookingReference,
    required super.name,
    required super.city,
    required super.bio,
    required super.online,
    required super.verified,
    required super.dates,
    super.age,
    super.work,
    super.photoUrl,
    super.interests,
  });

  /// Null when the answer has no member (`data: null`).
  static FeaturedMemberModel? fromJson(Object? json) {
    final map = asMap(json);
    if (map.isEmpty) return null;
    final photo = asStringOrNull(map['photo']);
    return FeaturedMemberModel(
      id: asInt(map['id']),
      bookingReference: asString(map['booking_reference']),
      name: asString(map['name']),
      age: asIntOrNull(map['age']),
      city: asString(map['city']),
      bio: asString(map['bio']),
      work: asStringOrNull(map['work']),
      interests: [
        for (final interest in asList(map['interests']))
          if (asStringOrNull(interest) case final value?) value,
      ],
      online: asBool(map['online']),
      verified: asBool(map['verified']),
      photoUrl: photo == null ? null : ApiSupport.resolveMediaUrl(photo),
      dates: _dates(map['dates']),
    );
  }
}
