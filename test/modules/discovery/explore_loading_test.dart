import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/bloc/explore_event.dart';
import 'package:luvzy_app/modules/discovery/explore/presentation/pages/explore_page.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card_skeleton.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/profile_title.dart';

void main() {
  testWidgets('first load shows a grid skeleton; a refresh keeps the cards', (
    tester,
  ) async {
    useTallScreen(tester);
    final kit = ModuleTestKit();
    final discovery = DiscoveryKit(kit);
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await discovery.dispose();
      await kit.dispose();
    });
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/home/explore', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(200, pageJson([memberJson(1, 'Mira')]));
    });
    await pumpApp(
      tester,
      BlocProvider(
        create: (_) => discovery.exploreBloc()..add(const ExploreStarted()),
        child: const ExplorePage(),
      ),
      mediaAuth: discovery.mediaAuth,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfileCardSkeleton), findsWidgets);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(ProfileCardSkeleton), findsNothing);
    expect(findProfileTitle('Mira', 26), findsOneWidget);

    kit.pushUpdate(['explore']);
    await letRealtimeArrive(tester);
    expect(find.byType(ProfileCardSkeleton), findsNothing);
    expect(findProfileTitle('Mira', 26), findsOneWidget);
    gates[1].complete();
    await tester.pumpAndSettle();
  });
}
