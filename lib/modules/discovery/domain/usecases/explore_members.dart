import '../entities/explore.dart';
import '../repositories/discovery_repository.dart';

/// One page of members for [scope] (everyone, online now, people the viewer
/// liked, or mutual matches) with search and filters.
class ExploreMembers {
  const ExploreMembers(this._repository);

  final DiscoveryRepository _repository;

  Future<MembersPage> call({
    ExploreScope scope = ExploreScope.all,
    ExploreFilters filters = const ExploreFilters(),
    int page = 1,
  }) => _repository.explore(scope: scope, filters: filters, page: page);
}
