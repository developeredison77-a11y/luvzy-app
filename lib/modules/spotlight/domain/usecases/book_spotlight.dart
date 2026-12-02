import '../entities/spotlight_booking.dart';
import '../repositories/spotlight_repository.dart';

/// Books and pays a Spotlight with coins (the server charges). Use the same
/// [idempotencyKey] for a retry of the same dates.
class BookSpotlight {
  const BookSpotlight(this._repository);

  final SpotlightRepository _repository;

  Future<SpotlightBookingResult> call({
    required List<String> dates,
    required String idempotencyKey,
  }) => _repository.book(dates: dates, idempotencyKey: idempotencyKey);
}
