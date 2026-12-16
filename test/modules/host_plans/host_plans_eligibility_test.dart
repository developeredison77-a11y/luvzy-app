import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/host_plans/data/models/host_plan_models.dart';
import 'package:luvzy_app/modules/host_plans/domain/entities/host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/repositories/host_plans_repository.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_current_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/get_host_plans.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/select_host_plan.dart';
import 'package:luvzy_app/modules/host_plans/domain/usecases/watch_host_plan_changes.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_bloc.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_event.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/bloc/host_plans_state.dart';
import 'package:luvzy_app/modules/host_plans/plans/presentation/pages/host_plans_page.dart';

import '../../helpers/pump_app.dart';

HostPlanModel _plan(
  int id,
  String name,
  int minimum, {
  required bool eligible,
  bool isDefault = false,
}) => HostPlanModel(
  id: id,
  name: name,
  slug: name.toLowerCase(),
  chatMessageLimit: 20,
  chatCoinsPerPackage: 10,
  audioCoinsPerMinute: 20,
  videoCoinsPerMinute: 40,
  minimumLifetimeWithdrawalMinor: minimum,
  eligible: eligible,
  isDefault: isDefault,
);

class _Repository implements HostPlansRepository {
  _Repository(this.plansList);
  final List<HostPlan> plansList;
  final int lifetime = 2500000;
  final selected = <int>[];
  final updates = StreamController<void>.broadcast();

  @override
  Future<List<HostPlan>> plans() async => plansList;
  @override
  Future<CurrentHostPlan> current() async => CurrentHostPlan(
    plan: plansList.first,
    changeIntervalDays: 7,
    lifetimeWithdrawnMinor: lifetime,
  );
  @override
  Future<CurrentHostPlan> select(int planId) async {
    selected.add(planId);
    return current();
  }

  @override
  Stream<void> watchChanges() => updates.stream;
}

HostPlansBloc _bloc(_Repository repo) => HostPlansBloc(
  getPlans: GetHostPlans(repo),
  getCurrent: GetCurrentHostPlan(repo),
  selectPlan: SelectHostPlan(repo),
  watchChanges: WatchHostPlanChanges(repo),
);

void main() {
  final friendly = _plan(1, 'Friendly', 0, eligible: true);
  final standard = _plan(2, 'Standard', 2000000, eligible: true);
  final premium = _plan(3, 'Premium', 5000000, eligible: false);

  test('plan and current models parse the eligibility fields', () {
    final plan = HostPlanModel.fromJson({
      'id': 3,
      'name': 'Premium',
      'slug': 'premium',
      'chat_message_limit': 20,
      'chat_coins_per_package': 20,
      'audio_coins_per_minute': 40,
      'video_coins_per_minute': 80,
      'minimum_lifetime_withdrawal_minor': 5000000,
      'eligible': false,
    });
    expect(plan.minimumLifetimeWithdrawalMinor, 5000000);
    expect(plan.eligible, isFalse);

    final current = CurrentHostPlanModel.fromJson({
      'plan': null,
      'change_interval_days': 7,
      'lifetime_withdrawn_minor': 2500000,
    });
    expect(current.lifetimeWithdrawnMinor, 2500000);
  });

  test('an older API without the fields counts as unlocked', () {
    final plan = HostPlanModel.fromJson({
      'id': 1,
      'name': 'Friendly',
      'slug': 'friendly',
      'chat_message_limit': 20,
      'chat_coins_per_package': 10,
      'audio_coins_per_minute': 20,
      'video_coins_per_minute': 40,
    });
    expect(plan.eligible, isTrue);
    expect(plan.minimumLifetimeWithdrawalMinor, 0);
    expect(
      CurrentHostPlanModel.fromJson({
        'change_interval_days': 7,
      }).lifetimeWithdrawnMinor,
      isNull,
    );
  });

  test('the bloc ignores a locked plan and sends an unlocked one', () async {
    final repo = _Repository([friendly, standard, premium]);
    final bloc = _bloc(repo);
    addTearDown(() async {
      await bloc.close();
      await repo.updates.close();
    });
    final ready = bloc.stream.firstWhere((s) => s is HostPlansLoaded);
    bloc.add(const HostPlansStarted());
    await ready;

    bloc.add(HostPlanSelected(premium));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(repo.selected, isEmpty);
    expect((bloc.state as HostPlansLoaded).switching, HostPlanSwitch.idle);

    bloc.add(HostPlanSelected(standard));
    await bloc.stream.firstWhere(
      (s) => s is HostPlansLoaded && s.switching == HostPlanSwitch.saved,
    );
    expect(repo.selected, [2]);
  });

  testWidgets('the default tag shows only when her plan is the default plan', (
    tester,
  ) async {
    for (final onDefault in [false, true]) {
      // Her plan has no selected-at date (after a system move-down too), but
      // only the default plan may be tagged "default".
      final repo = _Repository([
        _plan(
          onDefault ? 1 : 2,
          'Mine',
          0,
          eligible: true,
          isDefault: onDefault,
        ),
      ]);
      final bloc = _bloc(repo);
      addTearDown(() async {
        await bloc.close();
        await repo.updates.close();
      });
      bloc.add(const HostPlansStarted());
      await pumpApp(
        tester,
        const HostPlansPage(),
        scaffold: false,
        providers: [BlocProvider<HostPlansBloc>.value(value: bloc)],
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        find.text(appText.hostPlansDefaultTag),
        onDefault ? findsOneWidget : findsNothing,
      );
    }
  });

  testWidgets('the page explains the rule and disables locked plans', (
    tester,
  ) async {
    final repo = _Repository([friendly, standard, premium]);
    final bloc = _bloc(repo);
    addTearDown(() async {
      await bloc.close();
      await repo.updates.close();
    });
    bloc.add(const HostPlansStarted());
    await pumpApp(
      tester,
      const HostPlansPage(),
      scaffold: false,
      providers: [BlocProvider<HostPlansBloc>.value(value: bloc)],
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('How plans unlock'), findsOneWidget);
    expect(
      find.textContaining(
        'Friendly is open to everyone. Standard unlocks after ₹20,000 and '
        'Premium unlocks after ₹50,000 in total successful withdrawals.',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('You have withdrawn ₹25,000 so far.'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Locked'), 300);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('Unlocks after ₹50,000 withdrawn'), findsOneWidget);
    expect(find.text('Choose Standard'), findsOneWidget);
    expect(find.text('Choose Premium'), findsNothing);
  });
}
