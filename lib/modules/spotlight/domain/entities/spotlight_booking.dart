import 'package:equatable/equatable.dart';

enum SpotlightBookingStatus { confirmed, cancelled, other }

enum SpotlightPaymentStatus { paid, refunded, complimentary, other }

/// A Spotlight booking (`reference` SPL-…, dates `YYYY-MM-DD`).
class SpotlightBooking extends Equatable {
  const SpotlightBooking({
    required this.reference,
    required this.dates,
    required this.dayCount,
    required this.packageCode,
    required this.coinsCharged,
    required this.status,
    required this.paymentStatus,
    this.createdAt,
  });

  final String reference;
  final List<String> dates;
  final int dayCount;
  final String packageCode;
  final int coinsCharged;
  final SpotlightBookingStatus status;
  final SpotlightPaymentStatus paymentStatus;
  final DateTime? createdAt;

  @override
  List<Object?> get props => [
    reference,
    dates,
    dayCount,
    packageCode,
    coinsCharged,
    status,
    paymentStatus,
    createdAt,
  ];
}

/// The answer of a successful booking: the booking, the server's new coin
/// balance and its message.
class SpotlightBookingResult extends Equatable {
  const SpotlightBookingResult({
    required this.booking,
    required this.walletBalance,
    this.message,
  });

  final SpotlightBooking booking;
  final int walletBalance;
  final String? message;

  @override
  List<Object?> get props => [booking, walletBalance, message];
}
