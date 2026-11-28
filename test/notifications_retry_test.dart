import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/features/wallet/presentation/screens/wallet_screens.dart';

import 'support/fakes.dart';
import 'support/harness.dart';

void main() {
  testWidgets(
    'category switches request the server filter and reset pagination',
    (tester) async {
      final transport = FakeTransport()
        ..on('GET', '/notifications', (request) {
          final category = request.uri.queryParameters['category'] ?? 'all';
          final page = request.uri.queryParameters['page'] ?? '1';
          return jsonResponse(200, {
            'data': [
              {
                'id': page == '1' ? 1 : 2,
                'title': '$category page $page',
                'read_at': null,
              },
            ],
            'meta': {'last_page': 2, 'unread_count': 1},
          });
        });
      await pumpScreen(tester, const NotificationsScreen(), transport);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('all page 2'), findsOneWidget);
      await tester.ensureVisible(find.text('Chats'));
      await tester.tap(find.text('Chats'));
      await tester.pumpAndSettle();
      expect(find.text('chats page 1'), findsOneWidget);
      expect(find.text('all page 2'), findsNothing);
      final requests = transport.sent('GET', '/notifications');
      expect(requests.last.uri.queryParameters['category'], 'chats');
      expect(requests.last.uri.queryParameters['page'], '1');
    },
  );

  testWidgets('intermediate page failure remains retryable after refresh', (
    tester,
  ) async {
    var failPageTwo = false;
    final transport = FakeTransport()
      ..reply('PATCH', '/notifications/read-all', 200, {})
      ..on('GET', '/notifications', (request) {
        final page =
            int.tryParse(request.uri.queryParameters['page'] ?? '') ?? 1;
        if (page == 2 && failPageTwo) return jsonResponse(500, {});
        return jsonResponse(200, {
          'data': [
            {'id': page, 'title': 'Page $page', 'read_at': null},
          ],
          'meta': {'current_page': page, 'last_page': 3, 'unread_count': 3},
        });
      });
    await pumpScreen(tester, const NotificationsScreen(), transport);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Load more'));
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    failPageTwo = true;
    await tester.ensureVisible(find.text('Mark all read'));
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3'), findsOneWidget);
    expect(find.text('Retry page 2'), findsOneWidget);
    failPageTwo = false;
    await tester.ensureVisible(find.text('Retry page 2'));
    await tester.tap(find.text('Retry page 2'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2'), findsOneWidget);
    expect(find.text('Retry page 2'), findsNothing);
  });

  testWidgets('refreshes the first page and removes overlapping ids', (
    tester,
  ) async {
    var inserted = false;
    final transport = FakeTransport()
      ..on('GET', '/notifications', (request) {
        final page = request.uri.queryParameters['page'];
        final ids = page == '2' ? [2, 1] : (inserted ? [4, 3, 2] : [3, 2, 1]);
        return jsonResponse(200, {
          'data': [
            for (final id in ids)
              {'id': id, 'title': 'Item $id', 'read_at': null},
          ],
          'meta': {
            'current_page': page == '2' ? 2 : 1,
            'last_page': 2,
            'unread_count': 4,
          },
        });
      });
    await pumpScreen(tester, const NotificationsScreen(), transport);
    inserted = true;
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Item 4'), findsOneWidget);
    expect(find.text('Item 2'), findsOneWidget);
    expect(find.text('Item 1'), findsOneWidget);
  });

  testWidgets('loads older notifications and retries a failed page', (
    tester,
  ) async {
    var pageTwoRequests = 0;
    var readAll = false;
    final transport = FakeTransport()
      ..on('PATCH', '/notifications/read-all', (_) {
        readAll = true;
        return jsonResponse(200, {});
      })
      ..on('GET', '/notifications', (request) {
        final page = request.uri.queryParameters['page'];
        if (page == '2' && ++pageTwoRequests == 1) {
          return jsonResponse(500, {'message': 'Temporary error'});
        }
        return jsonResponse(200, {
          'data': [
            {
              'id': page == '2' ? 2 : 1,
              'title': page == '2' ? 'Older' : 'Newest',
              'read_at': readAll ? '2026-01-01' : null,
            },
          ],
          'meta': {
            'current_page': page == '2' ? 2 : 1,
            'last_page': 2,
            'unread_count': readAll ? 0 : 2,
          },
        });
      });
    await pumpScreen(tester, const NotificationsScreen(), transport);
    expect(find.text('Newest'), findsOneWidget);
    await tester.tap(find.text('Load more'));
    await tester.pumpAndSettle();
    expect(find.text('Newest'), findsOneWidget);
    expect(find.text('Retry loading more'), findsOneWidget);
    await tester.tap(find.text('Retry loading more'));
    await tester.pumpAndSettle();
    expect(find.text('Newest'), findsOneWidget);
    expect(find.text('Older'), findsOneWidget);
    expect(find.text('Load more'), findsNothing);
    expect(pageTwoRequests, 2);
    await tester.tap(find.text('Mark all read'));
    await tester.pumpAndSettle();
    expect(readAll, isTrue);
    expect(find.text('Older'), findsOneWidget);
    expect(pageTwoRequests, 3);
  });

  testWidgets('retry reloads the inbox after a temporary failure', (
    tester,
  ) async {
    final transport = FakeTransport()
      ..reply('GET', '/notifications', 500, {'message': 'Temporary error'});
    await pumpScreen(tester, const NotificationsScreen(), transport);
    expect(find.text('Inbox unavailable'), findsOneWidget);

    transport.reply('GET', '/notifications', 200, {'data': []});
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Your inbox is empty'), findsOneWidget);
    expect(transport.sent('GET', '/notifications').length, 2);
  });
}
