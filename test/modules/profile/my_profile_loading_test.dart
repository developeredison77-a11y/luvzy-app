import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_event.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/pages/my_profile_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('first load shows a skeleton; a reload keeps the profile', (
    tester,
  ) async {
    final kit = ModuleTestKit();
    final profile = ProfileKit(kit);
    addTearDown(() async {
      await profile.dispose();
      await kit.dispose();
    });
    profileRoutes(kit);
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/auth/me', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(200, accountJson(role: 'girl'));
    });
    useTallScreen(tester);
    await pumpApp(
      tester,
      BlocProvider<MyProfileBloc>(
        create: (_) => profile.myProfileBloc()..add(const MyProfileStarted()),
        child: const MyProfilePage(),
      ),
      mediaAuth: profile.mediaAuth,
      scaffold: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(PageSkeleton), findsOneWidget);
    expect(find.text('Asha Rao'), findsNothing);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(PageSkeleton), findsNothing);
    expect(find.text('Asha Rao'), findsOneWidget);

    kit.pushUpdate(['profile']);
    await letRealtimeArrive(tester);
    expect(calls, 2);
    expect(find.byType(PageSkeleton), findsNothing);
    expect(find.text('Asha Rao'), findsOneWidget);
    gates[1].complete();
    await tester.pumpAndSettle();
  });

  testWidgets('the presence switch confirms the new state with a toast', (
    tester,
  ) async {
    final kit = ModuleTestKit();
    final profile = ProfileKit(kit);
    addTearDown(() async {
      AppToast.dismiss();
      await profile.dispose();
      await kit.dispose();
    });
    profileRoutes(kit);
    kit.adapter.reply('GET', '/auth/me', 200, accountJson(role: 'girl'));
    kit.adapter.reply('PATCH', '/home/presence', 200, {'online': false});
    useTallScreen(tester);
    await pumpApp(
      tester,
      BlocProvider<MyProfileBloc>(
        create: (_) => profile.myProfileBloc()..add(const MyProfileStarted()),
        child: const MyProfilePage(),
      ),
      mediaAuth: profile.mediaAuth,
      scaffold: false,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    // The presence switch asks to confirm first.
    expect(kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
    await tester.tap(find.text('Go offline'));
    await tester.pumpAndSettle();
    expect(kit.adapter.sent('PATCH', '/home/presence'), hasLength(1));
    expect(find.text('You are offline now.'), findsOneWidget);
    await settleToasts(tester);
  });
}
