import '../../../discovery/domain/entities/received_like.dart';
import '../../../discovery/domain/repositories/discovery_repository.dart';

/// The newest few members who liked the viewer or showed interest, and how
/// many there are in total (the Home "Liked you" section).
class GetHomeLikes {
  const GetHomeLikes(this._repository);

  final DiscoveryRepository _repository;

  /// Cards Home shows.
  static const count = 6;

  Future<ReceivedLikesPage> call() =>
      _repository.likesReceived(page: 1, perPage: count);
}
