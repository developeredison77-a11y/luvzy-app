import '../../../../core/api/api_exception.dart';
import '../../../../core/realtime/realtime_hub.dart';
import '../../../../core/realtime/realtime_resource.dart';
import '../../../../core/utils/json_read.dart';
import '../../domain/entities/host_plan.dart';
import '../../domain/repositories/host_plans_repository.dart';
import '../datasources/host_plans_remote_data_source.dart';
import '../models/host_plan_models.dart';

class HostPlansRepositoryImpl implements HostPlansRepository {
  const HostPlansRepositoryImpl(this._remote, this._realtime);

  final HostPlansRemoteDataSource _remote;
  final RealtimeHub _realtime;

  @override
  Future<List<HostPlan>> plans() => guardApi(() async {
    final json = await _remote.plans();
    return [
      for (final raw in asList(json['data'])) HostPlanModel.fromJson(raw),
    ];
  });

  @override
  Future<CurrentHostPlan> current() => guardApi(() async {
    return CurrentHostPlanModel.fromJson((await _remote.current())['data']);
  });

  @override
  Future<CurrentHostPlan> select(int planId) => guardApi(() async {
    return CurrentHostPlanModel.fromJson(
      (await _remote.select(planId))['data'],
    );
  });

  @override
  Stream<void> watchChanges() => _realtime.changesOf(const {
    RealtimeResource.earnings,
    RealtimeResource.profile,
    RealtimeResource.account,
  }, ownChannelOnly: true);
}
