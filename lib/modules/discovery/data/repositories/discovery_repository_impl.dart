import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/active_profile.dart';
import '../../domain/entities/explore.dart';
import '../../domain/entities/interaction.dart';
import '../../domain/entities/member_presence.dart';
import '../../domain/entities/member_profile.dart';
import '../../domain/entities/received_like.dart';
import '../../domain/repositories/discovery_repository.dart';
import '../datasources/discovery_remote_data_source.dart';
import '../models/discovery_models.dart';

class DiscoveryRepositoryImpl implements DiscoveryRepository {
  const DiscoveryRepositoryImpl(this._remote, this._realtime);

  final DiscoveryRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<MembersPage> explore({
    required ExploreScope scope,
    required ExploreFilters filters,
    required int page,
  }) => guardApi(
    () async => MembersPageModel.fromJson(
      await _remote.explore(
        exploreQuery(scope: scope, filters: filters, page: page),
      ),
    ),
  );

  @override
  Future<ReceivedLikesPage> likesReceived({
    required int page,
    required int perPage,
    String query = '',
  }) => guardApi(() async {
    final text = query.trim();
    return ReceivedLikesPageModel.fromJson(
      await _remote.likesReceived({
        'page': page,
        'per_page': perPage,
        if (text.isNotEmpty) 'q': text,
      }),
    );
  });

  @override
  Future<ActiveProfiles> activeProfiles({int? limit}) => guardApi(
    () async => ActiveProfilesModel.fromJson(
      await _remote.activeProfiles(limit: limit),
    ),
  );

  @override
  Future<MemberDetail> memberDetail(int id) => guardApi(
    () async => MemberProfileModel.detail(await _remote.memberProfile(id)),
  );

  @override
  Future<bool> setInteraction(int id, InteractionType type, bool active) =>
      guardApi(() async {
        final json = await _remote.setInteraction(id, type.name, active);
        return asBool(json['active']);
      });

  @override
  Future<bool> setActiveProfileLike(String key, bool active) =>
      guardApi(() async {
        final json = await _remote.setActiveProfileLike(key, active);
        return asBool(json['active']);
      });

  @override
  Stream<void> watchChanges({bool excludePresenceOnly = false}) =>
      _realtime.changesOf(
        _watched,
        presenceBatches: excludePresenceOnly
            ? PresenceBatches.exclude
            : PresenceBatches.include,
      );

  @override
  Stream<void> watchPresenceOnlyChanges() =>
      _realtime.changesOf(_watched, presenceBatches: PresenceBatches.only);

  static const _watched = {
    RealtimeResource.home,
    RealtimeResource.explore,
    RealtimeResource.profiles,
    RealtimeResource.favorites,
    RealtimeResource.likes,
    RealtimeResource.presence,
  };

  @override
  Stream<List<MemberPresence>> watchPresence() => _realtime.presence.map(
    (batch) => [
      for (final entry in batch.entries)
        MemberPresence(id: entry.key, online: entry.value),
    ],
  );
}
