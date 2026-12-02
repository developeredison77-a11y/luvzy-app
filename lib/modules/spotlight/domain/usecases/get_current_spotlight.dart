import '../entities/featured_member.dart';
import '../repositories/spotlight_repository.dart';

/// Today's featured member for this viewer (Home shows it), or null.
class GetCurrentSpotlight {
  const GetCurrentSpotlight(this._repository);

  final SpotlightRepository _repository;

  Future<FeaturedMember?> call() => _repository.current();
}
