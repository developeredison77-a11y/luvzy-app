import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/errors/failure.dart';
import 'package:luvzy_app/modules/host_plans/domain/entities/host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/repositories/host_plans_repository.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_current_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_host_plans.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/select_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/watch_host_plan_changes.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_bloc.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_event.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_state.dart';

const plan = HostPlan(
  id: 2,
  name: 'Gold',
  slug: 'gold',
  chatMessageLimit: 20,
  chatCoinsPerPackage: 10,
  audioCoinsPerMinute: 4,
  videoCoinsPerMinute: 8,
);

class _Repository implements HostPlansRepository {
  final updates = StreamController<void>.broadcast();
  final next = DateTime.utc(2027, 1, 1);
  int currentReads = 0;
  int selections = 0;
  @override
  Future<List<HostPlan>> plans() async => [plan];
  @override
  Future<CurrentHostPlan> current() async => CurrentHostPlan(
    changeIntervalDays: 7,
    nextChangeAt: ++currentReads > 1 ? next : null,
  );
  @override
  Future<CurrentHostPlan> select(int planId) async {
    selections++;
    throw const Failure(
      FailureKind.conflict,
      statusCode: 409,
      serverMessage: 'Wait',
    );
  }

  @override
  Stream<void> watchChanges() => updates.stream;
}

void main() {
  test(
    'refused plan selection reloads authoritative next change date',
    () async {
      final repo = _Repository();
      final bloc = HostPlansBloc(
        getPlans: GetHostPlans(repo),
        getCurrent: GetCurrentHostPlan(repo),
        selectPlan: SelectHostPlan(repo),
        watchChanges: WatchHostPlanChanges(repo),
      );
      addTearDown(() async {
        await bloc.close();
        await repo.updates.close();
      });
      final ready = bloc.stream.firstWhere((s) => s is HostPlansLoaded);
      bloc.add(const HostPlansStarted());
      await ready;
      final reloaded = bloc.stream.firstWhere(
        (s) => s is HostPlansLoaded && s.current.nextChangeAt == repo.next,
      );
      bloc.add(const HostPlanSelected(plan));
      final state = await reloaded as HostPlansLoaded;
      expect(repo.selections, 1);
      expect(state.switching, HostPlanSwitch.failed);
      expect(state.switchFailure?.serverMessage, 'Wait');
      expect(repo.currentReads, 2);
    },
  );
}
