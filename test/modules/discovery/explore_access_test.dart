import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/auth/domain/entities/account.dart';
import 'package:luvzy_app/modules/auth/domain/entities/session_change.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_bloc.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_event.dart';
import 'package:luvzy_app/modules/auth/gate/presentation/bloc/auth_gate_state.dart';
import 'package:luvzy_app/modules/discovery/discovery_module.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';

import '../../fakes/auth/auth_test_kit.dart';
import '../../fakes/auth/fake_auth_repository.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

const _boy = Account(id: 1, name: 'Aarav', role: Account.roleBoy);
const _girl = Account(id: 2, name: 'Ananya', role: Account.roleGirl);

void main() {
  group('exploreRedirect', () {
    test('sends a girl home from Explore and the legacy Discover path', () {
      for (final path in [AppRoutes.explore, AppRoutes.discover]) {
        expect(
          exploreRedirect(const AuthGateActive(account: _girl), path),
          AppRoutes.home,
          reason: path,
        );
      }
    });

    test('lets a boy open Explore', () {
      expect(
        exploreRedirect(const AuthGateActive(account: _boy), AppRoutes.explore),
        isNull,
      );
    });

    test('does nothing while the account is unknown or on other pages', () {
      expect(
        exploreRedirect(const AuthGateActive(), AppRoutes.explore),
        isNull,
      );
      expect(
        exploreRedirect(const AuthGateChecking(), AppRoutes.explore),
        isNull,
      );
      expect(
        exploreRedirect(const AuthGateActive(account: _girl), AppRoutes.online),
        isNull,
      );
    });
  });

  group('Likes empty state Explore button', () {
    final en = appText;
    late ModuleTestKit kit;
    late DiscoveryKit discovery;
    late FakeAuthRepository auth;

    setUp(() {
      kit = ModuleTestKit();
      discovery = DiscoveryKit(kit, role: 'boy');
      auth = FakeAuthRepository();
    });

    tearDown(() async {
      await discovery.dispose();
      await kit.dispose();
    });

    Future<void> pumpEmpty(WidgetTester tester, Account account) async {
      kit.adapter.on(
        'GET',
        '/home/likes-received',
        (r) => FakeResponse.json(
          200,
          pageJson(const [], page: 1, last: 1, total: 0),
        ),
      );
      auth.onRestore = () async => SessionRestored(account);
      final gate = (await tester.runAsync(() async {
        final gate = gateFor(auth, HookLog());
        final resolved = gate.stream.first;
        gate.add(const AuthGateStarted());
        await resolved;
        return gate;
      }))!;
      addTearDown(gate.close);
      await pumpApp(
        tester,
        BlocProvider(
          create: (_) => discovery.likesBloc()..add(const LikesStarted()),
          child: const LikesPage(),
        ),
        providers: [BlocProvider<AuthGateBloc>.value(value: gate)],
        mediaAuth: discovery.mediaAuth,
      );
      await tester.pumpAndSettle();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
      });
    }

    testWidgets('a girl sees none', (tester) async {
      await pumpEmpty(tester, testActiveGirl);
      expect(find.text(en.discoveryLikesEmptyTitle), findsOneWidget);
      expect(find.text(en.commonNavExplorePeople), findsNothing);
    });

    testWidgets('a boy keeps it', (tester) async {
      await pumpEmpty(tester, testBoy);
      expect(find.text(en.discoveryLikesEmptyTitle), findsOneWidget);
      expect(find.text(en.commonNavExplorePeople), findsOneWidget);
    });
  });
}
