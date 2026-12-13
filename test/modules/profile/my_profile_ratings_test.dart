// The host's own profile shows her rating totals (server values) and links to
// the ratings page; boys and failed loads show no ratings row.
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_bloc.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_event.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/bloc/my_profile_state.dart';
import 'package:luvzy_app/modules/profile/my_profile/presentation/pages/my_profile_page.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/support/module_test_kit.dart';

Map<String, Object?> _ratings({double? average = 4.26, int total = 12}) => {
  'summary': {
    'average': average,
    'total': total,
    'distribution': {'1': 0, '2': 1, '3': 1, '4': 4, '5': 6},
  },
  'data': <Object?>[],
  'meta': {'current_page': 1, 'last_page': 1, 'per_page': 20, 'total': total},
};

void main() {
  late ModuleTestKit kit;
  late ProfileKit profile;

  setUp(() {
    kit = ModuleTestKit();
    profile = ProfileKit(kit);
  });

  tearDown(() async {
    await profile.dispose();
    await kit.dispose();
  });

  Future<void> pumpProfile(WidgetTester tester) async {
    // No photo, so the widget test makes no image request.
    final account = accountJson();
    kit.adapter.reply('GET', '/auth/me', 200, {
      'user': {...(account['user']! as Map<String, Object?>), 'photo': null},
    });
    useTallScreen(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => BlocProvider<MyProfileBloc>(
            create: (_) =>
                profile.myProfileBloc()..add(const MyProfileStarted()),
            child: const MyProfilePage(),
          ),
        ),
        GoRoute(
          path: AppRoutes.ratings,
          builder: (_, _) => const Scaffold(body: Text('ratings page')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<MediaAuth>.value(
        value: profile.mediaAuth,
        child: MaterialApp.router(theme: AppTheme.dark, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('bloc', () {
    test('a host loads the server totals', () async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/host/ratings', 200, _ratings());
      final bloc = profile.myProfileBloc()..add(const MyProfileStarted());
      addTearDown(bloc.close);
      final state =
          await bloc.stream.firstWhere((s) => s is MyProfileLoaded)
              as MyProfileLoaded;
      expect(state.ratings?.average, 4.26);
      expect(state.ratings?.total, 12);
    });

    test('a failed ratings load keeps the profile without a row', () async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/host/ratings', 500, {'message': 'Boom.'});
      final bloc = profile.myProfileBloc()..add(const MyProfileStarted());
      addTearDown(bloc.close);
      final state =
          await bloc.stream.firstWhere((s) => s is MyProfileLoaded)
              as MyProfileLoaded;
      expect(state.profile.name, 'Asha Rao');
      expect(state.ratings, isNull);
    });

    test('a boy never asks for ratings', () async {
      profileRoutes(kit, role: 'boy');
      var asked = false;
      kit.adapter.on('GET', '/host/ratings', (_) {
        asked = true;
        return FakeResponse.json(200, _ratings());
      });
      final bloc = profile.myProfileBloc()..add(const MyProfileStarted());
      addTearDown(bloc.close);
      final state =
          await bloc.stream.firstWhere((s) => s is MyProfileLoaded)
              as MyProfileLoaded;
      expect(state.ratings, isNull);
      expect(asked, isFalse);
    });
  });

  group('page', () {
    testWidgets('shows average and count and opens the ratings page', (
      tester,
    ) async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/host/ratings', 200, _ratings());
      await pumpProfile(tester);
      expect(find.text('Your ratings'), findsOneWidget);
      expect(find.text('★ 4.3 · 12 ratings'), findsOneWidget);
      await tester.tap(find.text('Your ratings'));
      await tester.pumpAndSettle();
      expect(find.text('ratings page'), findsOneWidget);
    });

    testWidgets('no ratings yet', (tester) async {
      profileRoutes(kit);
      kit.adapter.reply(
        'GET',
        '/host/ratings',
        200,
        _ratings(average: null, total: 0),
      );
      await pumpProfile(tester);
      expect(find.text('No ratings yet'), findsOneWidget);
    });

    testWidgets('no row when the totals cannot be loaded', (tester) async {
      profileRoutes(kit);
      kit.adapter.reply('GET', '/host/ratings', 500, {'message': 'Boom.'});
      await pumpProfile(tester);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text('Your ratings'), findsNothing);
    });
  });
}
