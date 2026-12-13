import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/matches/presentation/pages/matches_page.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/chat/chat_kit.dart' show pumpUntil;
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/profile_title.dart';

final _en = appText;

void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

/// Serves `/home/explore` for both tabs: mutual ids 1.., liked ids 1001..,
/// [pages] pages of [perPage] each.
FakeResponse _serve(
  RecordedRequest request, {
  required String role,
  int pages = 3,
  int perPage = 12,
}) {
  final q = request.uri.queryParameters;
  final page = int.parse(q['page'] ?? '1');
  final base = q.containsKey('favorites_only') ? 1000 : 0;
  return FakeResponse.json(
    200,
    pageJson(
      [
        for (var i = 0; i < perPage; i++)
          memberJson(
            base + (page - 1) * perPage + i + 1,
            'M${base + (page - 1) * perPage + i + 1}',
            role: role == 'boy' ? 'girl' : 'boy',
            liked: true,
          ),
      ],
      page: page,
      last: pages,
      total: pages * perPage,
    ),
  );
}

Future<FakeHttpAdapter> _pump(
  WidgetTester tester, {
  required String role,
  required FakeHandler handler,
}) async {
  _ignoreTestFontOverflow();
  useTallScreen(tester);
  final kit = ModuleTestKit();
  final discovery = DiscoveryKit(kit, role: role);
  kit.adapter.on('GET', '/home/explore', handler);
  addTearDown(() async {
    AppToast.dismiss();
    await tester.pumpWidget(const SizedBox());
    await discovery.dispose();
    await kit.dispose();
  });
  await pumpRouted(
    tester,
    mediaAuth: discovery.mediaAuth,
    initial: AppRoutes.matches,
    routes: [
      GoRoute(
        path: AppRoutes.matches,
        builder: (context, state) =>
            Scaffold(body: MatchesPage(createBloc: discovery.exploreBloc)),
      ),
      stubRoute(AppRoutes.explore, 'page-explore'),
      stubRoute(AppRoutes.likes, 'page-likes'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
    ],
  );
  return kit.adapter;
}

void main() {
  for (final role in const ['boy', 'girl']) {
    group('matches ($role viewer)', () {
      Iterable<String> asked(FakeHttpAdapter a, String scope) => a
          .sent('GET', '/home/explore')
          .where((r) => r.uri.queryParameters.containsKey(scope))
          .map((r) => r.uri.queryParameters['page'] ?? '1');

      testWidgets('scrolling loads the next page once, with a skeleton', (
        tester,
      ) async {
        final gate = Completer<void>();
        final adapter = await _pump(
          tester,
          role: role,
          handler: (request) async {
            if (request.uri.queryParameters['page'] == '2') {
              await gate.future;
            }
            return _serve(request, role: role);
          },
        );
        expect(find.text('Load more'), findsNothing);
        for (var i = 0; i < 4; i++) {
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -3000),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(asked(adapter, 'mutual_only'), ['1', '2']);
        gate.complete();
        await tester.pumpAndSettle();
        expect(findProfileTitle('M13', 26, skipOffstage: false), findsWidgets);
      });

      testWidgets('a failed page shows Try again and the retry appends', (
        tester,
      ) async {
        var failing = true;
        final adapter = await _pump(
          tester,
          role: role,
          handler: (request) {
            if (failing && request.uri.queryParameters['page'] == '2') {
              return FakeResponse.json(500, {'message': 'boom'});
            }
            return _serve(request, role: role);
          },
        );
        await tester.drag(
          find.byType(CustomScrollView),
          const Offset(0, -4000),
        );
        await pumpUntil(
          tester,
          () => find.text(_en.discoveryListTryAgain).evaluate().isNotEmpty,
        );
        failing = false;
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.text(_en.discoveryListTryAgain));
        await tester.pumpAndSettle();
        expect(asked(adapter, 'mutual_only'), ['1', '2', '2']);
        expect(find.text(_en.discoveryListTryAgain), findsNothing);
      });

      testWidgets('each tab keeps its own scroll position', (tester) async {
        final adapter = await _pump(
          tester,
          role: role,
          handler: (request) => _serve(request, role: role, pages: 1),
        );
        ScrollPosition position() => tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -60));
        await tester.pumpAndSettle();
        final mutual = position().pixels;
        expect(mutual, greaterThan(20));

        await tester.tap(find.text(_en.discoveryMatchesTabLiked));
        await tester.pumpAndSettle();
        expect(asked(adapter, 'favorites_only'), ['1']);
        expect(position().pixels, 0);
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -90));
        await tester.pumpAndSettle();
        final liked = position().pixels;

        await tester.tap(find.text(_en.commonNavMatches).last);
        await tester.pumpAndSettle();
        expect(position().pixels, closeTo(mutual, 1));
        await tester.tap(find.text(_en.discoveryMatchesTabLiked));
        await tester.pumpAndSettle();
        expect(position().pixels, closeTo(liked, 1));
        // The mutual tab was not reloaded by switching.
        expect(asked(adapter, 'mutual_only'), ['1']);
      });

      testWidgets('withdrawing removes the member from the list', (
        tester,
      ) async {
        final adapter = await _pump(
          tester,
          role: role,
          handler: (request) => _serve(request, role: role, pages: 1),
        );
        adapter.reply('PUT', '/home/interactions/1', 200, {'ok': true});
        expect(findProfileTitle('M1', 26), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('match-withdraw-1')));
        await tester.pumpAndSettle();
        expect(findProfileTitle('M1', 26), findsNothing);
        expect(findProfileTitle('M2', 26), findsOneWidget);
        // The server accepted the withdrawal: the member sees it confirmed.
        expect(
          find.text(role == 'boy' ? 'Like removed.' : 'Interest withdrawn.'),
          findsOneWidget,
        );
      });
    });
  }
}
