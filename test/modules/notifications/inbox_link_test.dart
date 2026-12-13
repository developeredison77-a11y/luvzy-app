// Inbox items with an image and a link: model parsing, the clicked
// engagement and navigation request of a tap, and the thumbnail.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/notifications/data/models/notification_models.dart';
import 'package:luvzy_app/modules/notifications/domain/entities/app_notification.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_event.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_state.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/widgets/notification_tile.dart';

import '../../fakes/notifications/notifications_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

Map<String, Object?> _item(
  int id, {
  String? link,
  String? image,
  String? readAt,
}) => {
  'id': id,
  'title': 'Note $id',
  'link': link,
  'image': image,
  'template_key': 'offer_welcome',
  'expires_at': '2030-01-01T00:00:00.000000Z',
  'read_at': readAt,
};

void main() {
  group('model', () {
    test('parses image, link, template key and expiry', () {
      final item = AppNotificationModel.fromJson(
        _item(1, link: '/wallet', image: 'https://cdn.example.com/a.png'),
      );
      expect(item.image, 'https://cdn.example.com/a.png');
      expect(item.link, '/wallet');
      expect(item.templateKey, 'offer_welcome');
      expect(item.expiresAt, DateTime.utc(2030));
    });

    test('missing or empty fields stay null', () {
      final item = AppNotificationModel.fromJson({
        'id': 2,
        'title': 'Plain',
        'image': '',
      });
      expect(item.image, isNull);
      expect(item.link, isNull);
      expect(item.templateKey, isNull);
      expect(item.expiresAt, isNull);
    });
  });

  group('bloc', () {
    late ModuleTestKit kit;
    late NotificationsKit notifications;
    late InboxBloc bloc;

    setUp(() {
      kit = ModuleTestKit();
      notifications = NotificationsKit(kit);
      bloc = notifications.inboxBloc();
    });

    tearDown(() async {
      await bloc.close();
      await kit.dispose();
    });

    Future<InboxLoaded> load(List<Map<String, Object?>> items) async {
      kit.adapter
        ..reply('GET', '/notifications', 200, {
          'data': items,
          'meta': {'last_page': 1, 'unread_count': 0},
        })
        ..reply('PATCH', '/notifications/read-all', 200, {})
        ..reply('PATCH', '/notifications/1/read', 200, {})
        ..reply('POST', '/notifications/1/engagement', 200, {});
      bloc.add(const InboxStarted());
      return await bloc.stream.firstWhere((s) => s is InboxLoaded)
          as InboxLoaded;
    }

    test(
      'a tap on a linked item reports clicked/inbox and asks to open',
      () async {
        final loaded = await load([_item(1, link: '/chats/12')]);
        final request = bloc.stream.firstWhere(
          (s) => s is InboxNavigationRequested,
        );
        bloc.add(InboxNotificationOpened(loaded.items.single));
        final state = await request as InboxNavigationRequested;
        expect(state.destination.path, AppRoutes.threadFor('12'));
        expect(state.destination.parent, AppRoutes.home);
        for (
          var i = 0;
          i < 100 &&
              kit.adapter.sent('POST', '/notifications/1/engagement').isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
        expect(
          kit.adapter.sent('POST', '/notifications/1/engagement').single.json,
          {'event': 'clicked', 'source': 'inbox'},
        );
      },
    );

    test(
      'an unknown link only marks read: no engagement, no navigation',
      () async {
        final loaded = await load([_item(1, link: 'https://evil.example/x')]);
        final states = <InboxState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(InboxNotificationOpened(loaded.items.single));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await sub.cancel();
        expect(states.whereType<InboxNavigationRequested>(), isEmpty);
        expect(
          kit.adapter.sent('POST', '/notifications/1/engagement'),
          isEmpty,
        );
        expect(
          kit.adapter.sent('PATCH', '/notifications/1/read'),
          hasLength(1),
        );
      },
    );

    test('an absent link behaves the same', () async {
      final loaded = await load([_item(1)]);
      bloc.add(InboxNotificationOpened(loaded.items.single));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(kit.adapter.sent('POST', '/notifications/1/engagement'), isEmpty);
      expect(bloc.state, isNot(isA<InboxNavigationRequested>()));
    });

    test('a failed engagement report never blocks the navigation', () async {
      final loaded = await load([_item(1, link: '/wallet')]);
      kit.adapter.reply('POST', '/notifications/1/engagement', 500, {
        'message': 'Boom.',
      });
      final request = bloc.stream.firstWhere(
        (s) => s is InboxNavigationRequested,
      );
      bloc.add(InboxNotificationOpened(loaded.items.single));
      final state = await request as InboxNavigationRequested;
      expect(state.destination.path, AppRoutes.wallet);
    });
  });

  group('tile', () {
    late ModuleTestKit kit;

    setUp(() => kit = ModuleTestKit());
    tearDown(() => kit.dispose());

    Future<void> pump(WidgetTester tester, AppNotification item) async {
      useTallScreen(tester);
      await pumpApp(
        tester,
        NotificationTile(notification: item, onTap: () {}),
        mediaAuth: NotificationsKit(kit).mediaAuth,
      );
      await tester.pump();
    }

    testWidgets('shows a thumbnail when there is an image', (tester) async {
      await pump(
        tester,
        AppNotificationModel.fromJson(
          _item(1, image: 'https://cdn.example.com/a.png'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('notification-image')), findsOneWidget);
      expect(find.text('Note 1'), findsOneWidget);
    });

    testWidgets('no image, no thumbnail', (tester) async {
      await pump(tester, AppNotificationModel.fromJson(_item(1)));
      expect(find.byKey(const ValueKey('notification-image')), findsNothing);
    });

    testWidgets('a failed image keeps the row with a fallback icon', (
      tester,
    ) async {
      await pump(
        tester,
        AppNotificationModel.fromJson(
          _item(1, image: 'https://cdn.example.com/missing.png'),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.image_outlined), findsOneWidget);
    });
  });
}
