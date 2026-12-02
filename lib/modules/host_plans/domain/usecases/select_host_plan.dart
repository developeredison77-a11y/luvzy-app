import '../entities/host_plan.dart';
import '../repositories/host_plans_repository.dart';

/// Switches the host to [plan] (`PUT /host/plans/selection`). The server
/// applies its change-wait rule and refuses when it has not ended.
class SelectHostPlan {
  const SelectHostPlan(this._repository);

  final HostPlansRepository _repository;

  Future<CurrentHostPlan> call(HostPlan plan) => _repository.select(plan.id);
}
