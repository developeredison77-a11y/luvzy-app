import '../entities/host_plan.dart';
import '../repositories/host_plans_repository.dart';

/// The host's own plan and when she may change it again.
class GetCurrentHostPlan {
  const GetCurrentHostPlan(this._repository);

  final HostPlansRepository _repository;

  Future<CurrentHostPlan> call() => _repository.current();
}
