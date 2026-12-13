import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_bloc.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_event.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_state.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/pages/blocked_page.dart';
import 'package:luvzy_app/shared/widgets/skeletons.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/safety/safety_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

/// One `/safety/blocked` page out of [ids] (a live list), 20 a page.
FakeResponse _page(RecordedRequest request, List<int> ids) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final last = ids.isEmpty ? 1 : (ids.length / 20).ceil();
  final slice = ids.skip((page - 1) * 20).take(20);
  return FakeResponse.json(
    200,
    blockedPageJson(
      [for (final id in slice) blockedJson(id, 'Member $id')],
      page: page,
      last: last,
      total: ids.length,
    ),
  );
}

/// Waits (real time) until [done] holds, for a request still on its way.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late ModuleTestKit kit;
  late SafetyKit safety;

  setUp(() {
    kit = ModuleTestKit();
    safety = SafetyKit(kit);
  });

  tearDown(() => kit.dispose());

  Iterable<RecordedRequest> sent() =>
      kit.adapter.sent('GET', '/safety/blocked');

  Future<void> pumpPage(WidgetTester tester, {Size? size}) async {
    if (size == null) {
      useTallScreen(tester);
    } else {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }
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
  }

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
    await pumpPage(tester);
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

  testWidgets(
    'a slow next page shows a skeleton footer and is asked for once',
    (tester) async {
      final ids = [for (var i = 1; i <= 60; i++) i];
      final gate = Completer<void>();
      kit.adapter.on('GET', '/safety/blocked', (r) async {
        if (r.uri.queryParameters['page'] == '2') await gate.future;
        return _page(r, ids);
      });
      // A short screen, so page 1 does not already end near the bottom.
      await pumpPage(tester, size: const Size(800, 900));
      expect(sent(), hasLength(1));

      for (var i = 0; i < 5; i++) {
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, -2000),
          3000,
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        sent().where((r) => r.uri.queryParameters['page'] == '2'),
        hasLength(1),
      );
      expect(sent(), hasLength(2));
      expect(find.byType(SkeletonListTile), findsWidgets);
      expect(find.text('Load more'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SkeletonListTile), findsNothing);
    },
  );

  testWidgets('a failed page shows Try again and the retry appends it', (
    tester,
  ) async {
    final ids = [for (var i = 1; i <= 25; i++) i];
    var failPage2 = true;
    kit.adapter.on('GET', '/safety/blocked', (r) {
      if (r.uri.queryParameters['page'] == '2' && failPage2) {
        return FakeResponse.json(500, {'message': 'Boom.'});
      }
      return _page(r, ids);
    });
    await pumpPage(tester, size: const Size(800, 900));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(sent(), hasLength(1));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.text('Boom.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    // Auto-load pauses while the failure shows.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(sent(), hasLength(2));

    failPage2 = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
    await tester.pumpAndSettle();
    expect(find.text('Member 25, 27 · blocked'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
    expect(sent(), hasLength(3));
  });

  testWidgets('the end of the list sends no more requests', (tester) async {
    final ids = [for (var i = 1; i <= 25; i++) i];
    kit.adapter.on('GET', '/safety/blocked', (r) => _page(r, ids));
    await pumpPage(tester, size: const Size(800, 900));
    await tester.scrollUntilVisible(find.text('Member 25, 27 · blocked'), 300);
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -3000),
      3000,
    );
    await tester.pumpAndSettle();
    expect(sent(), hasLength(2));
    expect(
      find.text('Unblocking lets the member find or message you again.'),
      findsOneWidget,
    );
  });

  group('BlockedBloc paging', () {
    late BlockedBloc bloc;

    setUp(() => bloc = safety.blockedBloc());
    tearDown(() => bloc.close());

    Future<BlockedLoaded> loaded([
      bool Function(BlockedLoaded s)? where,
    ]) async {
      bool ok(BlockedState s) => s is BlockedLoaded && (where?.call(s) ?? true);
      final current = bloc.state;
      if (ok(current)) return current as BlockedLoaded;
      return await bloc.stream.firstWhere(ok) as BlockedLoaded;
    }

    test('240 members over 12 pages arrive without duplicates', () async {
      final ids = [for (var i = 1; i <= 240; i++) i];
      kit.adapter.on('GET', '/safety/blocked', (r) => _page(r, ids));
      bloc.add(const BlockedStarted());
      await loaded();
      for (var page = 2; page <= 12; page++) {
        bloc.add(const BlockedLoadMoreRequested());
        await loaded((s) => s.items.length == page * 20);
      }
      final state = bloc.state as BlockedLoaded;
      expect(state.items.map((m) => m.id), ids);
      expect(state.hasMore, isFalse);
      expect(sent(), hasLength(12));
      expect(
        sent().every((r) => r.uri.queryParameters['per_page'] == '20'),
        isTrue,
      );
    });

    test('rapid load-more events send one request', () async {
      final ids = [for (var i = 1; i <= 100; i++) i];
      final gate = Completer<void>();
      kit.adapter.on('GET', '/safety/blocked', (r) async {
        if (r.uri.queryParameters['page'] == '2') await gate.future;
        return _page(r, ids);
      });
      bloc.add(const BlockedStarted());
      await loaded();
      for (var i = 0; i < 6; i++) {
        bloc.add(const BlockedLoadMoreRequested());
      }
      await loaded((s) => s.loadingMore);
      await _until(
        () => sent().any((r) => r.uri.queryParameters['page'] == '2'),
      );
      expect(
        sent().where((r) => r.uri.queryParameters['page'] == '2'),
        hasLength(1),
      );
      gate.complete();
      final done = await loaded((s) => !s.loadingMore && s.items.length > 20);
      expect(done.items, hasLength(40));
    });

    test('realtime keeps the rows loaded below page one', () async {
      final ids = [for (var i = 1; i <= 45; i++) i];
      kit.adapter.on('GET', '/safety/blocked', (r) => _page(r, ids));
      bloc.add(const BlockedStarted());
      await loaded();
      bloc.add(const BlockedLoadMoreRequested());
      await loaded((s) => s.items.length == 40);

      ids.insert(0, 900);
      kit.pushUpdate(['safety']);
      final state = await loaded((s) => s.items.first.id == 900);
      expect(state.items.map((m) => m.id), [
        900,
        for (var i = 1; i <= 40; i++) i,
      ]);
    });
  });
}
