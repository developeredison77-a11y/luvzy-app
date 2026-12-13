import '../entities/host_rating.dart';
import '../repositories/ratings_repository.dart';

/// A page of the ratings members gave the host.
class GetHostRatings {
  const GetHostRatings(this._repository);

  final RatingsRepository _repository;

  Future<RatingsPage> call({int page = 1}) => _repository.ratings(page: page);
}
