import '../entities/spotlight_availability.dart';
import '../repositories/spotlight_repository.dart';

/// Which days can be booked between [from] and [to] (`YYYY-MM-DD`).
class GetSpotlightAvailability {
  const GetSpotlightAvailability(this._repository);

  final SpotlightRepository _repository;

  Future<List<SpotlightDay>> call({required String from, required String to}) =>
      _repository.availability(from: from, to: to);
}
