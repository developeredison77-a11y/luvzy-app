import '../entities/host_plan.dart';
import '../repositories/host_plans_repository.dart';

/// The host plans with the server's prices and the host's earnings.
class GetHostPlans {
  const GetHostPlans(this._repository);

  final HostPlansRepository _repository;

  Future<List<HostPlan>> call() => _repository.plans();
}
