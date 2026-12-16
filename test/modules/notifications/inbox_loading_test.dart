import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_event.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_state.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/pages/inbox_page.dart';
import 'package:luvzy_app/shared/widgets/page_skeleton.dart';

import 'package:luvzy_app/modules/notifications/inbox/presentation/widgets/notification_tile.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/notifications/notifications_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

/// One `/notifications` page out of [ids] (a live list), 20 a page.
FakeResponse _page(RecordedRequest request, List<int> ids, {int unread = 5}) {
  final page = int.parse(request.uri.queryParameters['page'] ?? '1');
  final last = ids.isEmpty ? 1 : (ids.length / 20).ceil();
  final slice = ids.skip((page - 1) * 20).take(20);
  return FakeResponse.json(200, {
    'data': [
      for (final id in slice) {'id': id, 'title': 'Note $id', 'read_at': null},
    ],
    'meta': {'current_page': page, 'last_page': last, 'unread_count': unread},
  });
}

/// Waits (real time) until [done] holds, for a request still on its way.
Future<void> _until(bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  late ModuleTestKit kit;
  late NotificationsKit notifications;

  setUp(() {
    kit = ModuleTestKit();
    notifications = NotificationsKit(kit);
  });

  tearDown(() => kit.dispose());

  Iterable<RecordedRequest> sent() => kit.adapter.sent('GET', '/notifications');

  Iterable<RecordedRequest> sentPage(int page) =>
      sent().where((r) => r.uri.queryParameters['page'] == '$page');

  Future<void> pumpInbox(WidgetTester tester, {Size? size}) async {
    if (size == null) {
      useTallScreen(tester);
    } else {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
    }
    await pumpApp(
      tester,
      BlocProvider<InboxBloc>(
        create: (_) => notifications.inboxBloc()..add(const InboxStarted()),
        child: const InboxPage(),
      ),
      mediaAuth: notifications.mediaAuth,
      scaffold: false,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('first load shows a skeleton; a refresh keeps the items', (
    tester,
  ) async {
    final gates = [Completer<void>(), Completer<void>()];
    var calls = 0;
    kit.adapter.on('GET', '/notifications', (_) async {
      final call = calls++;
      await gates[call].future;
      return FakeResponse.json(200, {
        'data': [
          {'id': 1, 'title': 'Version ${call + 1}', 'read_at': null},
        ],
        'meta': {'last_page': 1, 'unread_count': 1},
      });
    });
    await pumpInbox(tester);
    expect(find.byType(PageSkeleton), findsOneWidget);
    expect(find.text('Version 1'), findsNothing);

    gates[0].complete();
    await tester.pumpAndSettle();
    expect(find.byType(PageSkeleton), findsNothing);
    expect(find.text('Version 1'), findsOneWidget);

    kit.pushUpdate(['notifications']);
    await letRealtimeArrive(tester);
    expect(calls, 2);
    expect(find.byType(PageSkeleton), findsNothing);
    expect(find.text('Version 1'), findsOneWidget);

    gates[1].complete();
    await tester.pumpAndSettle();
    expect(find.text('Version 2'), findsOneWidget);
  });

  testWidgets(
    'a slow next page shows a skeleton footer and is asked for once',
    (tester) async {
      final ids = [for (var i = 1; i <= 60; i++) i];
      final gate = Completer<void>();
      kit.adapter.on('GET', '/notifications', (r) async {
        if (r.uri.queryParameters['page'] == '2') await gate.future;
        return _page(r, ids);
      });
      // A short screen, so page 1 does not already end near the bottom.
      await pumpInbox(tester, size: const Size(800, 900));
      expect(sent(), hasLength(1));

      for (var i = 0; i < 5; i++) {
        await tester.fling(
          find.byType(CustomScrollView),
          const Offset(0, -2000),
          3000,
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(sentPage(2), hasLength(1));
      expect(sent(), hasLength(2));
      expect(find.byType(PageSkeleton), findsOneWidget);
      expect(find.text('Load more'), findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(PageSkeleton), findsNothing);
    },
  );

  testWidgets('the end of the list sends no more requests', (tester) async {
    final ids = [for (var i = 1; i <= 25; i++) i];
    kit.adapter.on('GET', '/notifications', (r) => _page(r, ids));
    await pumpInbox(tester, size: const Size(800, 900));
    await tester.scrollUntilVisible(
      find.text('Note 25'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -3000),
      3000,
    );
    await tester.pumpAndSettle();
    expect(sent(), hasLength(2));
    expect(find.text('Note 25'), findsOneWidget);
  });

  testWidgets(
    'entrance animation leaves paging alone: one request per page, no gaps or repeats',
    (tester) async {
      final ids = [for (var i = 1; i <= 45; i++) i];
      kit.adapter.on('GET', '/notifications', (r) => _page(r, ids));
      await pumpInbox(tester, size: const Size(800, 900));
      expect(sent(), hasLength(1));
      final seen = <int>{};
      for (var i = 0; i < 60 && !seen.contains(45); i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 50));
        for (final tile in tester.widgetList<NotificationTile>(
          find.byType(NotificationTile),
        )) {
          seen.add(tile.notification.id);
        }
      }
      await tester.pumpAndSettle();
      expect(seen, {for (final id in ids) id});
      expect(sentPage(1), hasLength(1));
      expect(sentPage(2), hasLength(1));
      expect(sentPage(3), hasLength(1));
      expect(sent(), hasLength(3));
      final built = tester
          .widgetList<NotificationTile>(find.byType(NotificationTile))
          .map((t) => t.notification.id)
          .toList();
      expect(built.toSet(), hasLength(built.length));
    },
  );

  testWidgets('a tab change drops a slow answer of the previous tab', (
    tester,
  ) async {
    final gate = Completer<void>();
    kit.adapter.on('GET', '/notifications', (r) async {
      final category = r.uri.queryParameters['category'] ?? 'all';
      final page = r.uri.queryParameters['page'] ?? '1';
      if (category == 'all' && page == '2') await gate.future;
      return FakeResponse.json(200, {
        'data': [
          for (var i = 1; i <= 20; i++)
            {
              'id':
                  (category == 'all' ? 0 : 1000) + (page == '2' ? 100 : 0) + i,
              'title': '$category $page-$i',
              'read_at': null,
            },
        ],
        'meta': {
          'current_page': int.parse(page),
          'last_page': 2,
          'unread_count': 1,
        },
      });
    });
    await pumpInbox(tester, size: const Size(800, 900));
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -2000),
      3000,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(sentPage(2), hasLength(1));

    await tester.scrollUntilVisible(
      find.text('Chats'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    // scrollUntilVisible stops as soon as the tab peeks in (it can still be
    // under the app bar): bring it fully into view.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Chats'));
    await tester.pump(const Duration(milliseconds: 100));
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('chats 1-1'), findsOneWidget);
    expect(find.textContaining('all 2-'), findsNothing);
    expect(find.textContaining('all 1-'), findsNothing);
  });

  group('InboxBloc paging', () {
    late InboxBloc bloc;

    setUp(() => bloc = notifications.inboxBloc());
    tearDown(() => bloc.close());

    Future<InboxLoaded> loaded([bool Function(InboxLoaded s)? where]) async {
      bool ok(InboxState s) => s is InboxLoaded && (where?.call(s) ?? true);
      final current = bloc.state;
      if (ok(current)) return current as InboxLoaded;
      return await bloc.stream.firstWhere(ok) as InboxLoaded;
    }

    test('240 notifications over 12 pages arrive without duplicates', () async {
      final ids = [for (var i = 240; i >= 1; i--) i];
      kit.adapter.on('GET', '/notifications', (r) => _page(r, ids));
      bloc.add(const InboxStarted());
      await loaded();
      for (var page = 2; page <= 12; page++) {
        bloc.add(const InboxLoadMoreRequested());
        await loaded((s) => s.items.length == page * 20);
      }
      final state = bloc.state as InboxLoaded;
      expect(state.items.map((n) => n.id), ids);
      expect(state.hasMore, isFalse);
      expect(sent(), hasLength(12));
    });

    test('rapid load-more events send one request', () async {
      final ids = [for (var i = 100; i >= 1; i--) i];
      final gate = Completer<void>();
      kit.adapter.on('GET', '/notifications', (r) async {
        if (r.uri.queryParameters['page'] == '2') await gate.future;
        return _page(r, ids);
      });
      bloc.add(const InboxStarted());
      await loaded();
      for (var i = 0; i < 6; i++) {
        bloc.add(const InboxLoadMoreRequested());
      }
      await loaded((s) => s.loadingMore);
      await _until(() => sentPage(2).isNotEmpty);
      expect(sentPage(2), hasLength(1));
      gate.complete();
      final done = await loaded((s) => !s.loadingMore && s.items.length > 20);
      expect(done.items, hasLength(40));
    });

    test('realtime keeps the rows loaded below page one', () async {
      final ids = [for (var i = 45; i >= 1; i--) i];
      kit.adapter.on('GET', '/notifications', (r) => _page(r, ids));
      bloc.add(const InboxStarted());
      await loaded();
      bloc.add(const InboxLoadMoreRequested());
      await loaded((s) => s.items.length == 40);

      ids.insert(0, 900);
      kit.pushUpdate(['notifications']);
      final state = await loaded((s) => s.items.first.id == 900);
      expect(state.items.map((n) => n.id), [
        900,
        for (var i = 45; i >= 6; i--) i,
      ]);
      expect(sentPage(2), hasLength(1));
    });

    test('opening an unread notification patches it and the count', () async {
      kit.adapter
        ..on('PATCH', '/notifications/2/read', (_) {
          return FakeResponse.json(200, {'data': {}});
        })
        ..on('GET', '/notifications', (r) => _page(r, [3, 2, 1], unread: 3));
      bloc.add(const InboxStarted());
      final first = await loaded();
      expect(first.unreadCount, 3);
      bloc.add(InboxNotificationOpened(first.items[1]));
      final state = await loaded(
        (s) => !s.actionInProgress && s.items[1].readAt != null,
      );
      expect(state.unreadCount, 2);
      expect(state.items[0].isUnread, isTrue);
      expect(state.items[2].isUnread, isTrue);
      expect(sent(), hasLength(1));
    });
  });
}
