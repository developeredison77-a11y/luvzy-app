import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/features/calls/data/call_repository.dart';
import 'package:luvzy_app/features/calls/presentation/screens/calls_screen.dart';

import 'call_controller_test.dart' show callJson;
import 'support/fakes.dart';
import 'support/harness.dart';

Map<String, Object?> _page(List<Map<String, Object?>> calls) => {
  'data': calls,
  'meta': {'current_page': 1, 'last_page': 1},
};

FakeTransport _transport(List<Map<String, Object?>> Function() calls) =>
    FakeTransport()
      ..reply('GET', '/calls/config', 200, {
        'data': {'enabled': true, 'app_id': 'agora-app'},
      })
      ..reply('GET', '/home/random-call-profiles', 200, {'data': []})
      ..on('GET', '/calls', (_) => jsonResponse(200, _page(calls())));

void main() {
  group('CallRepository.hideCall', () {
    test('sends DELETE /calls/{id}', () async {
      final transport = FakeTransport()
        ..reply('DELETE', '/calls/7', 200, {
          'data': {'id': 7, 'hidden': true},
        });
      await CallRepository(testApi(transport)).hideCall(7);
      expect(transport.sent('DELETE', '/calls/7'), hasLength(1));
    });

    test('surfaces the server message when the call is still live', () async {
      final transport = FakeTransport()
        ..reply('DELETE', '/calls/7', 409, {
          'message': 'You can remove a call after it has ended.',
        });
      await expectLater(
        CallRepository(testApi(transport)).hideCall(7),
        throwsA(
          isA<CustomerApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having(
                (e) => e.message,
                'message',
                'You can remove a call after it has ended.',
              ),
        ),
      );
    });

    test('reports a network failure', () async {
      final transport = FakeTransport()
        ..on('DELETE', '/calls/7', (_) => throw const SocketException('down'));
      await expectLater(
        CallRepository(testApi(transport)).hideCall(7),
        throwsA(isA<CustomerApiException>()),
      );
    });
  });

  group('call log swipe to delete', () {
    final ended = callJson(id: 11, status: 'ended', duration: 30)
      ..['peer'] = {'id': 9, 'name': 'Ananya', 'age': 24, 'role': 'girl'};
    final other = callJson(id: 12, status: 'ended', duration: 90)
      ..['peer'] = {'id': 10, 'name': 'Meera', 'age': 25, 'role': 'girl'};
    final live = callJson(id: 13, status: 'ongoing')
      ..['peer'] = {'id': 14, 'name': 'Kavya', 'age': 27, 'role': 'girl'};

    Future<void> swipe(WidgetTester tester, String name) async {
      await tester.drag(
        find.ancestor(of: find.text(name), matching: find.byType(Dismissible)),
        const Offset(-700, 0),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('hides the call on the server and keeps it gone', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      var hidden = false;
      final transport = _transport(() => [if (!hidden) ended, other])
        ..on('DELETE', '/calls/11', (_) {
          hidden = true;
          return jsonResponse(200, {
            'data': {'id': 11, 'hidden': true},
          });
        });
      await pumpScreen(tester, const CallsScreen(), transport);
      expect(find.text('Ananya'), findsOneWidget);

      await swipe(tester, 'Ananya');

      expect(transport.sent('DELETE', '/calls/11'), hasLength(1));
      expect(find.text('Ananya'), findsNothing);
      expect(find.text('Meera'), findsOneWidget);
      // The history was reloaded from the server, not just filtered locally.
      expect(transport.sent('GET', '/calls').length, greaterThanOrEqualTo(2));
    });

    testWidgets('restores the row and shows the server message on 409', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = _transport(() => [ended, other])
        ..reply('DELETE', '/calls/11', 409, {
          'message': 'You can remove a call after it has ended.',
        });
      await pumpScreen(tester, const CallsScreen(), transport);

      await swipe(tester, 'Ananya');

      expect(transport.sent('DELETE', '/calls/11'), hasLength(1));
      expect(find.text('Ananya'), findsOneWidget);
      expect(
        find.text('You can remove a call after it has ended.'),
        findsOneWidget,
      );
    });

    testWidgets('restores the row and shows a message on a network error', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = _transport(() => [ended, other])
        ..on('DELETE', '/calls/11', (_) => throw const SocketException('down'));
      await pumpScreen(tester, const CallsScreen(), transport);

      await swipe(tester, 'Ananya');

      expect(find.text('Ananya'), findsOneWidget);
      expect(
        find.text(
          'Could not reach LUVZY. Check the API address and connection.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('ringing and ongoing calls cannot be swiped away', (
      tester,
    ) async {
      ignoreTestFontOverflow();
      final transport = _transport(() => [live, ended]);
      await pumpScreen(tester, const CallsScreen(), transport);

      await swipe(tester, 'Kavya');

      expect(find.text('Kavya'), findsOneWidget);
      expect(transport.sent('DELETE', '/calls/13'), isEmpty);
    });
  });
}
