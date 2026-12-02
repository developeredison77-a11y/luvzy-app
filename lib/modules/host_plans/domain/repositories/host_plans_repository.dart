import '../entities/host_plan.dart';

/// Host plans (hosts only; a forbidden `Failure` otherwise). Throws
/// `Failure`.
abstract interface class HostPlansRepository {
  /// The plans the host can choose from.
  Future<List<HostPlan>> plans();

  Future<CurrentHostPlan> current();

  /// Switches to [planId]; the server refuses while the wait runs.
  Future<CurrentHostPlan> select(int planId);

  /// Fires when plans or the host may have changed (realtime `earnings`,
  /// `profile`, `account`).
  Stream<void> watchChanges();
}
