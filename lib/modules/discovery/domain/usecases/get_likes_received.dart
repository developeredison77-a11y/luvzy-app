import '../entities/received_like.dart';
import '../repositories/discovery_repository.dart';

/// The liked-you list: members who liked the viewer or showed interest.
class GetLikesReceived {
  const GetLikesReceived(this._repository);

  final DiscoveryRepository _repository;

  static const pageSize = 24;

  Future<ReceivedLikesPage> call({int page = 1, String query = ''}) =>
      _repository.likesReceived(page: page, perPage: pageSize, query: query);
}
