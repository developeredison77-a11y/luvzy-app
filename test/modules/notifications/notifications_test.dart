import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/modules/notifications/domain/entities/app_notification.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_unread_notification_count.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/get_notification_preferences.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_notifications_enabled.dart';
import 'package:luvzy_app/modules/notifications/domain/usecases/set_offline_alerts_enabled.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_bloc.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_event.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/bloc/inbox_state.dart';
import 'package:luvzy_app/modules/notifications/inbox/presentation/pages/inbox_page.dart';
import 'package:luvzy_app/shared/widgets/member_avatar.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/notifications/notifications_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ModuleTestKit kit;
  late NotificationsKit notifications;

  setUp(() {
    kit = ModuleTestKit();
    notifications = NotificationsKit(kit);
  });

  tearDown(() => kit.dispose());

  Future<void> pumpInbox(WidgetTester tester) async {
    useTallScreen(tester);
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

  group('inbox page (ported from notifications_retry_test)', () {
    testWidgets(
      'category switches request the server filter and reset pagination',
      (tester) async {
        kit.adapter.on('GET', '/notifications', (request) {
          final category = request.uri.queryParameters['category'] ?? 'all';
          final page = request.uri.queryParameters['page'] ?? '1';
          return FakeResponse.json(200, {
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
        await pumpInbox(tester);
        // The short first page chains the second without a button.
        expect(find.text('all page 2'), findsOneWidget);
        expect(find.text('Load more'), findsNothing);
        await tester.tap(find.text('Chats'));
        await tester.pumpAndSettle();
        expect(find.text('chats page 1'), findsOneWidget);
        expect(find.text('all page 2'), findsNothing);
        final requests = kit.adapter.sent('GET', '/notifications').toList();
        final firstChats = requests.firstWhere(
          (r) => r.uri.queryParameters['category'] == 'chats',
        );
        expect(firstChats.uri.queryParameters['page'], '1');
      },
    );

    testWidgets('mark all read patches loaded rows without reloading pages', (
      tester,
    ) async {
      var readAll = false;
      var readAllCalls = 0;
      kit.adapter
        ..on('PATCH', '/notifications/read-all', (_) {
          // The automatic mark on open fails (silently); the button works.
          if (++readAllCalls == 1) return FakeResponse.json(500, {});
          readAll = true;
          return FakeResponse.json(200, {});
        })
        ..on('GET', '/notifications', (request) {
          final page =
              int.tryParse(request.uri.queryParameters['page'] ?? '') ?? 1;
          return FakeResponse.json(200, {
            'data': [
              {'id': page, 'title': 'Page $page', 'read_at': null},
            ],
            'meta': {'current_page': page, 'last_page': 3, 'unread_count': 3},
          });
        });
      await pumpInbox(tester);
      expect(find.text('Page 3'), findsOneWidget);
      expect(kit.adapter.sent('GET', '/notifications'), hasLength(3));
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(readAll, isTrue);
      expect(find.text('Page 1'), findsOneWidget);
      expect(find.text('Page 3'), findsOneWidget);
      // No page was fetched again.
      expect(kit.adapter.sent('GET', '/notifications'), hasLength(3));
      expect(find.text('All notifications marked as read.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('opening the page marks everything read, without a toast', (
      tester,
    ) async {
      var readAllCalls = 0;
      kit.adapter
        ..on('PATCH', '/notifications/read-all', (_) {
          readAllCalls++;
          return FakeResponse.json(200, {});
        })
        ..on('GET', '/notifications', (request) {
          return FakeResponse.json(200, {
            'data': [
              {'id': 1, 'title': 'New like', 'read_at': null},
              {'id': 2, 'title': 'New message', 'read_at': null},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'unread_count': 2},
          });
        });
      await pumpInbox(tester);
      expect(readAllCalls, 1);
      final state = tester
          .element(find.byType(InboxPage))
          .read<InboxBloc>()
          .state;
      expect(state, isA<InboxLoaded>());
      expect((state as InboxLoaded).unreadCount, 0);
      expect(state.items.every((n) => !n.isUnread), isTrue);
      // Silent: not the "Mark all read" toast.
      expect(find.text('All notifications marked as read.'), findsNothing);
      final markAll = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Mark all read'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(markAll.onPressed, isNull);
    });

    testWidgets('opening a page with nothing unread sends no mark request', (
      tester,
    ) async {
      var readAllCalls = 0;
      kit.adapter
        ..on('PATCH', '/notifications/read-all', (_) {
          readAllCalls++;
          return FakeResponse.json(200, {});
        })
        ..on('GET', '/notifications', (request) {
          return FakeResponse.json(200, {
            'data': [
              {'id': 1, 'title': 'Old', 'read_at': '2026-01-01'},
            ],
            'meta': {'current_page': 1, 'last_page': 1, 'unread_count': 0},
          });
        });
      await pumpInbox(tester);
      expect(readAllCalls, 0);
    });

    testWidgets('a realtime change merges page one and keeps older rows', (
      tester,
    ) async {
      var inserted = false;
      kit.adapter.on('GET', '/notifications', (request) {
        final page = request.uri.queryParameters['page'];
        final ids = page == '2' ? [1] : (inserted ? [4, 3] : [3, 2]);
        return FakeResponse.json(200, {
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
      await pumpInbox(tester);
      expect(find.text('Item 1'), findsOneWidget);
      expect(kit.adapter.sent('GET', '/notifications'), hasLength(2));
      inserted = true;
      kit.pushUpdate(['notifications']);
      await letRealtimeArrive(tester);
      expect(find.text('Item 4'), findsOneWidget);
      expect(find.text('Item 3'), findsOneWidget);
      expect(find.text('Item 2'), findsOneWidget);
      expect(find.text('Item 1'), findsOneWidget);
      // One more request: page one. Page two is not fetched again.
      expect(kit.adapter.sent('GET', '/notifications'), hasLength(3));
    });

    testWidgets(
      'a failed older page shows Try again and the retry appends it',
      (tester) async {
        var pageTwoRequests = 0;
        var readAll = false;
        var readAllCalls = 0;
        kit.adapter
          ..on('PATCH', '/notifications/read-all', (_) {
            // The automatic mark on open fails (silently); the button works.
            if (++readAllCalls == 1) return FakeResponse.json(500, {});
            readAll = true;
            return FakeResponse.json(200, {});
          })
          ..on('GET', '/notifications', (request) {
            final page = request.uri.queryParameters['page'];
            if (page == '2' && ++pageTwoRequests == 1) {
              return FakeResponse.json(500, {'message': 'Temporary error'});
            }
            return FakeResponse.json(200, {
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
        await pumpInbox(tester);
        expect(find.text('Newest'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        // Auto-load pauses while the failure shows.
        expect(pageTwoRequests, 1);
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.text('Newest'), findsOneWidget);
        expect(find.text('Older'), findsOneWidget);
        expect(find.text('Try again'), findsNothing);
        expect(find.text('Load more'), findsNothing);
        expect(pageTwoRequests, 2);
        await tester.tap(find.text('Mark all read'));
        await tester.pumpAndSettle();
        expect(readAll, isTrue);
        expect(find.text('Older'), findsOneWidget);
        expect(pageTwoRequests, 2);
        expect(find.text('All notifications marked as read.'), findsOneWidget);
        await settleToasts(tester);
      },
    );

    testWidgets('retry reloads the inbox after a temporary failure', (
      tester,
    ) async {
      kit.adapter.reply('GET', '/notifications', 500, {
        'message': 'Temporary error',
      });
      await pumpInbox(tester);
      expect(find.text('Inbox unavailable'), findsOneWidget);

      kit.adapter.reply('GET', '/notifications', 200, {'data': []});
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Your inbox is empty'), findsOneWidget);
      expect(kit.adapter.sent('GET', '/notifications').length, 2);
    });
  });

  group('inbox page', () {
    testWidgets('tapping an unread notification marks it read', (tester) async {
      var read = false;
      kit.adapter
        ..on('PATCH', '/notifications/5/read', (_) {
          read = true;
          return FakeResponse.json(200, {'data': {}});
        })
        ..on(
          'GET',
          '/notifications',
          (_) => FakeResponse.json(200, {
            'data': [
              {
                'id': 5,
                'title': 'Asha liked you',
                'message': 'Say hello.',
                'category': 'matches',
                'person': {'id': 42, 'name': 'Asha', 'photo': null},
                'read_at': read ? '2026-11-19T06:30:00Z' : null,
                'created_at': '2026-11-19T06:30:00Z',
              },
            ],
            'meta': {'last_page': 1, 'unread_count': read ? 0 : 1},
          }),
        );
      await pumpInbox(tester);
      expect(find.text('Asha liked you'), findsOneWidget);
      expect(find.byType(MemberAvatar), findsOneWidget);
      await tester.tap(find.text('Asha liked you'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('PATCH', '/notifications/5/read'), hasLength(1));
      // The row is patched in place; the list is not fetched again.
      expect(kit.adapter.sent('GET', '/notifications'), hasLength(1));
      // Nothing unread is left: "Mark all read" is off, a second tap is free.
      final markAll = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Mark all read'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(markAll.onPressed, isNull);
      await tester.tap(find.text('Asha liked you'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('PATCH', '/notifications/5/read'), hasLength(1));
    });

    testWidgets('a failed mark all read shows the error', (tester) async {
      kit.adapter
        ..reply('PATCH', '/notifications/read-all', 429, {})
        ..reply('GET', '/notifications', 200, {
          'data': [
            {'id': 1, 'title': 'New', 'read_at': null},
          ],
          'meta': {'last_page': 1, 'unread_count': 1},
        });
      await pumpInbox(tester);
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(
        find.text('Too many attempts. Please wait a moment and try again.'),
        findsOneWidget,
      );
      expect(find.text('New'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a realtime notifications update refreshes the inbox', (
      tester,
    ) async {
      var calls = 0;
      kit.adapter.on('GET', '/notifications', (_) {
        calls++;
        return FakeResponse.json(200, {
          'data': [
            {'id': calls, 'title': 'Version $calls', 'read_at': null},
          ],
          'meta': {'last_page': 1, 'unread_count': 1},
        });
      });
      await pumpInbox(tester);
      expect(find.text('Version 1'), findsOneWidget);
      kit.pushUpdate(['chat']);
      await letRealtimeArrive(tester);
      expect(calls, 1);
      kit.pushUpdate(['notifications']);
      await letRealtimeArrive(tester);
      expect(find.text('Version 2'), findsOneWidget);
    });

    testWidgets('renders in English for a non-English locale', (tester) async {
      kit.adapter.reply('GET', '/notifications', 200, {'data': []});
      useTallScreen(tester);
      await pumpApp(
        tester,
        BlocProvider<InboxBloc>(
          create: (_) => notifications.inboxBloc()..add(const InboxStarted()),
          child: const InboxPage(),
        ),
        mediaAuth: notifications.mediaAuth,
        locale: const Locale('ml'),
        scaffold: false,
      );
      await tester.pumpAndSettle();
      expect(find.text('Your inbox is empty'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('repository and exported use cases', () {
    test('the all tab sends no category; others do', () async {
      kit.adapter.reply('GET', '/notifications', 200, {
        'data': [
          {
            'id': 3,
            'title': 'Ravi messaged you',
            'message': 'Hi',
            'type': 'chat.message',
            'category': 'chats',
            'person': {
              'id': 9,
              'name': 'Ravi',
              'photo': 'http://localhost/api/v1/home/profiles/9/photo',
            },
            'read_at': null,
            'created_at': '2026-11-19T06:30:00Z',
          },
        ],
        'meta': {
          'current_page': 1,
          'last_page': 4,
          'unread_count': 7,
          'counts': {'all': 30, 'chats': 12, 'unknown': 1},
        },
      });
      final page = await notifications.repository.page(
        category: NotificationCategory.all,
        page: 1,
      );
      await notifications.repository.page(
        category: NotificationCategory.chats,
        page: 2,
      );
      final sent = kit.adapter.sent('GET', '/notifications').toList();
      expect(sent[0].uri.queryParameters, {'page': '1'});
      expect(sent[1].uri.queryParameters, {'category': 'chats', 'page': '2'});
      final item = page.items.single;
      expect(item.category, NotificationCategory.chats);
      expect(item.person?.name, 'Ravi');
      expect(
        item.person?.photoUrl,
        'https://api.test/api/v1/home/profiles/9/photo',
      );
      expect(item.isUnread, isTrue);
      expect(page.lastPage, 4);
      expect(page.unreadCount, 7);
      expect(page.counts, {
        NotificationCategory.all: 30,
        NotificationCategory.chats: 12,
      });
    });

    test('GetUnreadNotificationCount reads meta.unread_count', () async {
      kit.adapter.reply('GET', '/notifications', 200, {
        'data': [],
        'meta': {'unread_count': 5},
      });
      expect(await GetUnreadNotificationCount(notifications.repository)(), 5);
    });

    test('preferences parse the host-only offline alerts flag', () async {
      kit.adapter.reply('GET', '/notification-preferences', 200, {
        'notifications_enabled': true,
        'promotional_notifications_enabled': false,
        'offline_alerts_enabled': false,
      });
      final host = await GetNotificationPreferences(notifications.repository)();
      expect(host.offlineAlertsEnabled, isFalse);
      expect(host.promotionalEnabled, isFalse);

      kit.adapter.reply('GET', '/notification-preferences', 200, {
        'notifications_enabled': true,
        'promotional_notifications_enabled': true,
      });
      final boy = await GetNotificationPreferences(notifications.repository)();
      expect(boy.offlineAlertsEnabled, isNull);
    });

    test('SetOfflineAlertsEnabled patches only its own field', () async {
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'offline_alerts_enabled': true,
      });
      final saved = await SetOfflineAlertsEnabled(notifications.repository)(
        true,
      );
      expect(saved, isTrue);
      expect(kit.adapter.requests.single.json, {
        'offline_alerts_enabled': true,
      });
    });

    test('SetNotificationsEnabled patches the preference', () async {
      kit.adapter.reply('PATCH', '/notification-preferences', 200, {
        'notifications_enabled': false,
      });
      final saved = await SetNotificationsEnabled(notifications.repository)(
        false,
      );
      expect(saved, isFalse);
      expect(kit.adapter.requests.single.json, {
        'notifications_enabled': false,
      });
    });

    test('the bloc keeps loaded rows while the next page failed', () async {
      kit.adapter.on('GET', '/notifications', (request) {
        final page = request.uri.queryParameters['page'];
        return page == '2'
            ? FakeResponse.json(503, {})
            : FakeResponse.json(200, {
                'data': [
                  {'id': 1, 'title': 'One', 'read_at': null},
                ],
                'meta': {'last_page': 2, 'unread_count': 1},
              });
      });
      final bloc = notifications.inboxBloc();
      addTearDown(bloc.close);
      bloc.add(const InboxStarted());
      await bloc.stream.firstWhere((s) => s is InboxLoaded);
      bloc.add(const InboxLoadMoreRequested());
      final state =
          await bloc.stream.firstWhere(
                (s) => s is InboxLoaded && s.loadMoreFailure != null,
              )
              as InboxLoaded;
      expect(state.items.map((n) => n.title), ['One']);
      expect(state.hasMore, isTrue);
      expect(state.loadingMore, isFalse);
    });
  });

  test(
    'a successful mark-read tells listeners at once (the bell resets without realtime)',
    () async {
      kit.adapter.on(
        'PATCH',
        '/notifications/read-all',
        (_) => FakeResponse.json(200, {}),
      );
      var changes = 0;
      final sub = notifications.repository
          .watchChanges(includeLocalReads: true)
          .listen((_) => changes++);
      await notifications.repository.markAllRead();
      await Future<void>.delayed(Duration.zero);
      expect(changes, 1);
      await sub.cancel();
    },
  );

  test('a failed mark-read does not signal a change', () async {
    kit.adapter.reply('PATCH', '/notifications/read-all', 500, {});
    var changes = 0;
    final sub = notifications.repository
        .watchChanges(includeLocalReads: true)
        .listen((_) => changes++);
    await expectLater(
      notifications.repository.markAllRead(),
      throwsA(anything),
    );
    await Future<void>.delayed(Duration.zero);
    expect(changes, 0);
    await sub.cancel();
  });
}
