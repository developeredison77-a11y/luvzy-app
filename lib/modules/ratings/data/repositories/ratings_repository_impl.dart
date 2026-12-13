import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../domain/entities/host_rating.dart';
import '../../domain/repositories/ratings_repository.dart';
import '../datasources/ratings_remote_data_source.dart';
import '../models/ratings_models.dart';

class RatingsRepositoryImpl implements RatingsRepository {
  const RatingsRepositoryImpl(this._remote, this._realtime);

  /// Rows per page the screen asks for.
  static const perPage = 20;

  final RatingsRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<RatingsPage> ratings({int page = 1}) => guardApi(
    () async =>
        RatingsModels.page(await _remote.ratings(page: page, perPage: perPage)),
  );

  /// A rating comes with a `member.page.updated` for `earnings`.
  @override
  Stream<void> watchChanges() =>
      _realtime.changesOf(const {RealtimeResource.earnings});
}
