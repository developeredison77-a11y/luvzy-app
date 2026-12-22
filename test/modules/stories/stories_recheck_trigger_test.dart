// The Home stories re-check: an app resume or a Home reselect asks the rail
// to look again at the stories switch, at most once per 30 seconds.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_bloc.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/bloc/stories_rail_event.dart';
import 'package:luvzy_app/modules/stories/rail/presentation/widgets/stories_recheck_trigger.dart';
import 'package:luvzy_app/shared/widgets/tab_reselect_scope.dart';

import '../../fakes/stories/stories_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  late ModuleTestKit kit;
  late StoriesKit stories;
  late StoriesRailBloc bloc;
  late ValueNotifier<int> reselects;
  late DateTime clock;

  setUp(() {
    kit = ModuleTestKit();
    stories = StoriesKit(kit)..replyStories();
    clock = DateTime(2026, 12, 20, 10);
    bloc = stories.railBloc(now: () => clock);
    reselects = ValueNotifier(0);
  });
  tearDown(() async {
    await bloc.close();
    reselects.dispose();
    await stories.dispose();
    await kit.dispose();
  });

  int settingsRequests() =>
      kit.adapter.sent('GET', '/home/stories/settings').length;

  /// Lets the fake API answer (Dio completes through zero-length timers).
  Future<void> settle(WidgetTester tester) async {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }

  Future<void> pumpTrigger(WidgetTester tester) async {
    bloc.add(const StoriesRailStarted());
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<StoriesRailBloc>.value(
          value: bloc,
          child: TabReselectScope(
            homeReselects: reselects,
            child: const StoriesRecheckTrigger(child: SizedBox()),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('a Home reselect re-checks after 30 seconds, not before', (
    tester,
  ) async {
    await pumpTrigger(tester);
    final base = settingsRequests();
    reselects.value++;
    await settle(tester);
    expect(settingsRequests(), base);

    clock = clock.add(const Duration(seconds: 31));
    reselects.value++;
    await settle(tester);
    expect(settingsRequests(), base + 1);
  });

  testWidgets('an app resume re-checks after 30 seconds', (tester) async {
    await pumpTrigger(tester);
    final base = settingsRequests();
    clock = clock.add(const Duration(seconds: 31));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settle(tester);
    expect(settingsRequests(), base + 1);
  });
}
