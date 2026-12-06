import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_bloc.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_event.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/pages/blocked_page.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/safety/safety_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ModuleTestKit kit;
  late SafetyKit safety;

  setUp(() {
    kit = ModuleTestKit();
    safety = SafetyKit(kit);
  });

  tearDown(() => kit.dispose());

  testWidgets('first load shows a skeleton; a refresh keeps the list', (
    tester,
  ) async {
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/safety/blocked', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(200, blockedPageJson([blockedJson(7, 'Mira')]));
    });
    useTallScreen(tester);
    await pumpApp(
      tester,
      BlocProvider<BlockedBloc>(
        create: (_) => safety.blockedBloc()..add(const BlockedStarted()),
        child: const BlockedPage(),
      ),
      mediaAuth: safety.mediaAuth,
      scaffold: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsWidgets);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Mira, 27 · blocked'), findsOneWidget);

    kit.pushUpdate(['safety']);
    await letRealtimeArrive(tester);
    expect(calls, 2);
    expect(find.byType(SkeletonListTile), findsNothing);
    expect(find.text('Mira, 27 · blocked'), findsOneWidget);
    gates[1].complete();
    await tester.pumpAndSettle();
  });
}
