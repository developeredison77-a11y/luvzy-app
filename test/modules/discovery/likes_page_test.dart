import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/bloc/likes_event.dart';
import 'package:luvzy_app/modules/discovery/likes/presentation/pages/likes_page.dart';
import 'package:luvzy_app/modules/discovery/presentation/widgets/discovery_skeletons.dart';
import 'package:luvzy_app/shared/widgets/profile_card/profile_card.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/discovery/discovery_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

const _perPage = 24;

/// One `/home/likes-received` page out of [ids], [_perPage] rows a page.
FakeResponse _page(RecordedRequest request, List<int> ids) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final last = ids.isEmpty ? 1 : (ids.length / _perPage).ceil();
  final slice = ids.skip((page - 1) * _perPage).take(_perPage);
  return FakeResponse.json(
    200,
    pageJson(
      [for (final id in slice) likeJson(id, 'Member $id')],
      page: page,
      last: last,
      total: ids.length,
    ),
  );
}

/// The test font is wider than the real one: ignore overflow reports.
void _ignoreTestFontOverflow() {
  final original = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    original?.call(details);
  };
  addTearDown(() => FlutterError.onError = original);
}

void main() {
  final en = appText;

  for (final role in const ['boy', 'girl']) {
    group('LikesPage ($role viewer)', () {
      late ModuleTestKit kit;
      late DiscoveryKit discovery;

      setUp(() {
        _ignoreTestFontOverflow();
        kit = ModuleTestKit();
        discovery = DiscoveryKit(kit, role: role);
      });

      tearDown(() async {
        await discovery.dispose();
        await kit.dispose();
      });

      Iterable<RecordedRequest> sent() =>
          kit.adapter.sent('GET', '/home/likes-received');

      Iterable<RecordedRequest> sentPage(int page) =>
          sent().where((r) => r.uri.queryParameters['page'] == '$page');

      /// A phone-sized screen, so one page is taller than the viewport.
      Future<void> pumpPage(WidgetTester tester) async {
        tester.view.physicalSize = const Size(800, 1200);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await pumpApp(
          tester,
          BlocProvider(
            create: (_) => discovery.likesBloc()..add(const LikesStarted()),
            child: const LikesPage(),
          ),
          mediaAuth: discovery.mediaAuth,
        );
        await tester.pumpAndSettle();
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
        });
      }

      Future<void> fling(WidgetTester tester) async {
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, -3000),
          4000,
        );
        await tester.pump(const Duration(milliseconds: 100));
      }

      double offset(WidgetTester tester) => tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .pixels;

      testWidgets('loads the next page near the bottom, with no Load more', (
        tester,
      ) async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        await pumpPage(tester);
        expect(sent().single.uri.queryParameters['per_page'], '24');
        expect(find.text('Load more'), findsNothing);
        expect(find.text('Member 1'), findsWidgets);

        await fling(tester);
        await tester.pumpAndSettle();
        expect(sentPage(2), hasLength(1));
        expect(find.text('Load more'), findsNothing);
      });

      testWidgets('a slow page shows a skeleton footer and one request', (
        tester,
      ) async {
        final ids = [for (var i = 1; i <= 100; i++) i];
        final gate = Completer<void>();
        kit.adapter.on('GET', '/home/likes-received', (r) async {
          if (r.uri.queryParameters['page'] == '2') await gate.future;
          return _page(r, ids);
        });
        await pumpPage(tester);
        expect(find.byType(MemberRowsSkeleton), findsNothing);

        for (var i = 0; i < 5; i++) {
          await fling(tester);
        }
        expect(sentPage(2), hasLength(1));
        expect(sent(), hasLength(2));
        expect(find.byType(MemberRowsSkeleton), findsOneWidget);

        gate.complete();
        await tester.pumpAndSettle();
        expect(find.byType(MemberRowsSkeleton), findsNothing);
      });

      testWidgets('a failed page shows Try again; the retry appends it', (
        tester,
      ) async {
        final ids = [for (var i = 1; i <= 40; i++) i];
        var failPage2 = true;
        kit.adapter.on('GET', '/home/likes-received', (r) {
          if (r.uri.queryParameters['page'] == '2' && failPage2) {
            return FakeResponse.json(500, {'message': 'Boom.'});
          }
          return _page(r, ids);
        });
        await pumpPage(tester);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(find.text('Boom.'), findsOneWidget);
        expect(find.text(en.discoveryListTryAgain), findsOneWidget);

        // Auto-load waits for the retry.
        await fling(tester);
        await tester.pumpAndSettle();
        expect(sent(), hasLength(2));

        failPage2 = false;
        await tester.tap(find.text(en.discoveryListTryAgain));
        await tester.pumpAndSettle();
        expect(sentPage(2), hasLength(2));
        expect(find.text(en.discoveryListTryAgain), findsNothing);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(find.text('Member 40'), findsWidgets);
        expect(find.text('Boom.'), findsNothing);
      });

      testWidgets('the end of the list sends no more requests', (tester) async {
        final ids = [for (var i = 1; i <= 30; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        await pumpPage(tester);
        await fling(tester);
        await tester.pumpAndSettle();
        await fling(tester);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(sent(), hasLength(2));
        expect(find.text('Member 30'), findsWidgets);
        expect(find.textContaining('Showing'), findsNothing);
      });

      testWidgets('240 likes load without duplicates and build lazily', (
        tester,
      ) async {
        final ids = [for (var i = 1; i <= 240; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        await pumpPage(tester);
        for (var i = 0; i < 40 && sent().length < 10; i++) {
          await fling(tester);
          await tester.pumpAndSettle();
        }
        expect(sent(), hasLength(10));
        expect(
          sent().map((r) => r.uri.queryParameters['page']).toSet(),
          hasLength(10),
        );
        await fling(tester);
        await tester.pumpAndSettle();
        expect(sent(), hasLength(10));
        expect(find.byType(ProfileCard).evaluate().length, lessThan(40));
        expect(find.text('Member 240'), findsWidgets);
      });

      testWidgets('a realtime update keeps the rows and the scroll offset', (
        tester,
      ) async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, ids));
        await pumpPage(tester);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(sentPage(2), hasLength(1));
        final before = offset(tester);
        expect(before, greaterThan(0));

        kit.pushUpdate(['home']);
        await letRealtimeArriveUntil(tester, () => sentPage(1).length > 1);
        expect(sentPage(1), hasLength(2));
        expect(offset(tester), before);
        expect(find.text('Member 1'), findsNothing);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(sentPage(3), hasLength(1));
      });

      testWidgets('a new search restarts at the top', (tester) async {
        final ids = [for (var i = 1; i <= 60; i++) i];
        kit.adapter.on('GET', '/home/likes-received', (r) {
          if (r.uri.queryParameters['q'] == 'Asha') {
            return FakeResponse.json(
              200,
              pageJson([likeJson(500, 'Asha')], total: 1),
            );
          }
          return _page(r, ids);
        });
        await pumpPage(tester);
        await fling(tester);
        await tester.pumpAndSettle();
        expect(offset(tester), greaterThan(0));

        await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Asha');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        expect(offset(tester), 0);
        expect(find.text('Asha'), findsWidgets);
        expect(find.text('Member 1'), findsNothing);
        expect(
          sent().where((r) => r.uri.queryParameters['q'] == 'Asha'),
          hasLength(1),
        );
      });

      testWidgets('no likes shows the empty state', (tester) async {
        kit.adapter.on('GET', '/home/likes-received', (r) => _page(r, []));
        await pumpPage(tester);
        expect(find.text(en.discoveryLikesEmptyTitle), findsOneWidget);
        expect(find.byType(ProfileCard), findsNothing);
        expect(sent(), hasLength(1));
      });
    });
  }
}
