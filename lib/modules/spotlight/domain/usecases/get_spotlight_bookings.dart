import '../entities/spotlight_booking.dart';
import '../repositories/spotlight_repository.dart';

/// The member's Spotlight bookings. Home reads it for the booking status.
class GetSpotlightBookings {
  const GetSpotlightBookings(this._repository);

  final SpotlightRepository _repository;

  Future<List<SpotlightBooking>> call() => _repository.bookings();
}
