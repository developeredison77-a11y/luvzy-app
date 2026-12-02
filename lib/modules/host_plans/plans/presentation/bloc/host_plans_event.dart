import 'dart:async';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/host_plan.dart';

sealed class HostPlansEvent extends Equatable {
  const HostPlansEvent();

  @override
  List<Object?> get props => [];
}

/// The page opened: load the plans and follow live updates.
final class HostPlansStarted extends HostPlansEvent {
  const HostPlansStarted();
}

final class HostPlansRetried extends HostPlansEvent {
  const HostPlansRetried();
}

/// Pull to refresh or a live change.
final class HostPlansRefreshRequested extends HostPlansEvent {
  const HostPlansRefreshRequested({this.done});

  final Completer<void>? done;
}

/// The host confirmed switching to [plan].
final class HostPlanSelected extends HostPlansEvent {
  const HostPlanSelected(this.plan);

  final HostPlan plan;

  @override
  List<Object?> get props => [plan];
}

/// The page showed the result of a switch (or its refusal).
final class HostPlanNoticeDismissed extends HostPlansEvent {
  const HostPlanNoticeDismissed();
}
