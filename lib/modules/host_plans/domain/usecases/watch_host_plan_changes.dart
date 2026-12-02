import '../repositories/host_plans_repository.dart';

/// Live updates for the plans page.
class WatchHostPlanChanges {
  const WatchHostPlanChanges(this._repository);

  final HostPlansRepository _repository;

  Stream<void> call() => _repository.watchChanges();
}
