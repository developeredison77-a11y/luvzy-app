import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/host_plan.dart';

sealed class HostPlansState extends Equatable {
  const HostPlansState();

  @override
  List<Object?> get props => [];
}

final class HostPlansInitial extends HostPlansState {
  const HostPlansInitial();
}

final class HostPlansLoading extends HostPlansState {
  const HostPlansLoading();
}

/// The account is not a paid host (the server answered 403).
final class HostPlansNotHost extends HostPlansState {
  const HostPlansNotHost();
}

final class HostPlansFailure extends HostPlansState {
  const HostPlansFailure(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// Where a plan switch stands.
enum HostPlanSwitch { idle, saving, saved, failed }

final class HostPlansLoaded extends HostPlansState {
  const HostPlansLoaded({
    required this.plans,
    required this.current,
    this.switching = HostPlanSwitch.idle,
    this.switchingTo,
    this.switchFailure,
  });

  final List<HostPlan> plans;
  final CurrentHostPlan current;
  final HostPlanSwitch switching;

  /// The plan being switched to (while saving) or just switched to.
  final HostPlan? switchingTo;

  /// The server's refusal when [switching] is [HostPlanSwitch.failed].
  final Failure? switchFailure;

  bool get saving => switching == HostPlanSwitch.saving;

  @override
  List<Object?> get props => [
    plans,
    current,
    switching,
    switchingTo,
    switchFailure,
  ];
}
