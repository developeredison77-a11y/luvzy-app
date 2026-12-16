import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/bloc/member_profile_event.dart';
import 'package:luvzy_app/modules/discovery/member_profile/presentation/pages/member_profile_page.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';

void main() {
  testWidgets('loading draws the real profile as bones: announced once, not '
      'tappable, no requests but the profile', (tester) async {
    useTallScreen(tester);
    final semantics = tester.ensureSemantics();
    final kit = ModuleTestKit();
    final discovery = DiscoveryKit(kit);
    final gate = Completer<FakeResponse>();
    kit.adapter.on('GET', '/home/profiles/1', (_) => gate.future);
    addTearDown(() async {
      if (!gate.isCompleted) {
        gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
      }
      await tester.pumpWidget(const SizedBox());
      await discovery.dispose();
      await kit.dispose();
    });
    await pumpRouted(
      tester,
      mediaAuth: discovery.mediaAuth,
      initial: AppRoutes.memberProfileFor(1),
      routes: [
        GoRoute(
          path: AppRoutes.memberProfile,
          builder: (context, state) => Scaffold(
            body: BlocProvider(
              create: (_) =>
                  discovery.memberBloc(1)..add(const MemberProfileStarted()),
              child: const MemberProfilePage(),
            ),
          ),
        ),
      ],
    );

    expect(find.byType(PageSkeleton), findsOneWidget);
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    // The placeholder's text is never announced.
    expect(find.bySemanticsLabel(RegExp('Aadhya')), findsNothing);
    // Only the profile and the viewer's account were requested (no photo).
    final paths = kit.adapter.requests.map((r) => r.path).toSet();
    expect(paths, {'/home/profiles/1', '/auth/me'});
    // Taps do nothing: the placeholder buttons are not hit-testable.
    await tester.tap(find.text('Like'), warnIfMissed: false);
    expect(kit.adapter.requests.map((r) => r.path).toSet(), paths);
    gate.complete(FakeResponse.json(500, {'message': 'Boom.'}));
    await tester.pumpAndSettle();
    semantics.dispose();
  });
}
