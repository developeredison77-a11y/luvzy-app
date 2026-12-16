import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/host_plan.dart';
import '../../../domain/usecases/get_current_host_plan.dart';
import '../../../domain/usecases/get_host_plans.dart';
import '../../../domain/usecases/select_host_plan.dart';
import '../../../domain/usecases/watch_host_plan_changes.dart';
import 'host_plans_event.dart';
import 'host_plans_state.dart';

/// The host's plans: the server's catalogue, her current plan and the
/// switch. Prices and earnings are the server's; the change wait is the
/// server's too (a refused switch reloads her real next change date).
class HostPlansBloc extends Bloc<HostPlansEvent, HostPlansState> {
  HostPlansBloc({
    required GetHostPlans getPlans,
    required GetCurrentHostPlan getCurrent,
    required SelectHostPlan selectPlan,
    required WatchHostPlanChanges watchChanges,
  }) : _getPlans = getPlans,
       _getCurrent = getCurrent,
       _selectPlan = selectPlan,
       _watchChanges = watchChanges,
       super(const HostPlansInitial()) {
    on<HostPlansStarted>(_onStarted);
    on<HostPlansRetried>((event, emit) => _load(emit, showLoading: true));
    on<HostPlansRefreshRequested>(_onRefresh);
    on<HostPlanSelected>(_onSelected);
    on<HostPlanNoticeDismissed>(_onDismissed);
  }

  final GetHostPlans _getPlans;
  final GetCurrentHostPlan _getCurrent;
  final SelectHostPlan _selectPlan;
  final WatchHostPlanChanges _watchChanges;
  StreamSubscription<void>? _changes;
  int _generation = 0;

  Future<void> _onStarted(
    HostPlansStarted event,
    Emitter<HostPlansState> emit,
  ) async {
    await _changes?.cancel();
    _changes = _watchChanges().listen(
      (_) => add(const HostPlansRefreshRequested()),
    );
    await _load(emit, showLoading: true);
  }

  Future<void> _onRefresh(
    HostPlansRefreshRequested event,
    Emitter<HostPlansState> emit,
  ) async {
    try {
      final current = state;
      // Never replace a switch in progress with a reload.
      if (current is HostPlansLoaded && current.saving) return;
      await _load(emit, showLoading: current is! HostPlansLoaded);
    } finally {
      event.done?.complete();
    }
  }

  Future<void> _load(
    Emitter<HostPlansState> emit, {
    required bool showLoading,
  }) async {
    final generation = ++_generation;
    if (showLoading) emit(const HostPlansLoading());
    try {
      final results = await Future.wait<Object?>([_getPlans(), _getCurrent()]);
      if (generation != _generation || isClosed) return;
      final previous = state;
      emit(
        HostPlansLoaded(
          plans: results[0]! as List<HostPlan>,
          current: results[1]! as CurrentHostPlan,
          // A notice about the last switch stays until it is dismissed.
          switching: previous is HostPlansLoaded
              ? previous.switching
              : HostPlanSwitch.idle,
          switchingTo: previous is HostPlansLoaded
              ? previous.switchingTo
              : null,
          switchFailure: previous is HostPlansLoaded
              ? previous.switchFailure
              : null,
        ),
      );
    } on Failure catch (failure) {
      if (generation != _generation || isClosed) return;
      if (failure.kind == FailureKind.forbidden) {
        emit(const HostPlansNotHost());
      } else if (state is! HostPlansLoaded) {
        emit(HostPlansFailure(failure));
      }
    }
  }

  Future<void> _onSelected(
    HostPlanSelected event,
    Emitter<HostPlansState> emit,
  ) async {
    final current = state;
    if (current is! HostPlansLoaded || current.saving) return;
    // A locked plan is never sent: the card is disabled, and the server stays
    // the authority if a stale page gets here.
    if (!event.plan.eligible) return;
    emit(
      HostPlansLoaded(
        plans: current.plans,
        current: current.current,
        switching: HostPlanSwitch.saving,
        switchingTo: event.plan,
      ),
    );
    try {
      final updated = await _selectPlan(event.plan);
      emit(
        HostPlansLoaded(
          plans: current.plans,
          current: updated,
          switching: HostPlanSwitch.saved,
          switchingTo: event.plan,
        ),
      );
    } on Failure catch (failure) {
      emit(
        HostPlansLoaded(
          plans: current.plans,
          current: current.current,
          switching: HostPlanSwitch.failed,
          switchingTo: event.plan,
          switchFailure: failure,
        ),
      );
      // The server refused (for example her wait has not ended): reload so
      // the page shows her real next change date.
      await _load(emit, showLoading: false);
    }
  }

  void _onDismissed(
    HostPlanNoticeDismissed event,
    Emitter<HostPlansState> emit,
  ) {
    final current = state;
    if (current is! HostPlansLoaded || current.saving) return;
    emit(HostPlansLoaded(plans: current.plans, current: current.current));
  }

  @override
  Future<void> close() async {
    await _changes?.cancel();
    return super.close();
  }
}
