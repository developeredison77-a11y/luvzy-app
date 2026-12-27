// Notification link whitelist and tap routing in every app state.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/push/notification_links.dart';
import 'package:luvzy_app/core/push/notification_tap_source.dart';
import 'package:luvzy_app/core/push/notification_taps.dart';

class _FakeSource implements NotificationTapSource {
  NotificationTapEvent? initial;
  final _events = StreamController<NotificationTapEvent>.broadcast();

  @override
  Future<NotificationTapEvent?> initialTap() async {
    final taken = initial;
    initial = null;
    return taken;
  }

  @override
  Stream<NotificationTapEvent> get events => _events.stream;

  void emit(NotificationTapEvent event) => _events.add(event);
}

NotificationTapEvent _tap(String link, {int? id = 7}) =>
    NotificationTapEvent(foreground: false, link: link, notificationId: id);

const _session = SessionContext(userId: 1, role: 'boy', isActive: true);

void main() {
  group('NotificationLinks', () {
    test('every whitelisted path opens its own page', () {
      expect(NotificationLinks.resolve('/home').path, AppRoutes.home);
      expect(NotificationLinks.resolve('/calls').path, AppRoutes.calls);
      expect(NotificationLinks.resolve('/wallet').path, AppRoutes.wallet);
      expect(NotificationLinks.resolve('/earnings').path, AppRoutes.earnings);
      expect(
        NotificationLinks.resolve('/notifications').path,
        AppRoutes.notifications,
      );
      expect(NotificationLinks.resolve('/settings').path, AppRoutes.settings);
      expect(
        NotificationLinks.resolve('/host-plans').path,
        AppRoutes.hostPlans,
      );
      expect(NotificationLinks.resolve('/spotlight').path, AppRoutes.spotlight);
      expect(NotificationLinks.resolve('/chats').path, AppRoutes.chats);
      expect(NotificationLinks.resolve('/referrals').path, AppRoutes.referrals);
    });

    test('a chat or a profile keeps Home underneath', () {
      final chat = NotificationLinks.resolve('/chats/12');
      expect(chat.path, '/chats/12');
      expect(chat.parent, AppRoutes.home);
      final profile = NotificationLinks.resolve('/profile/5');
      expect(profile.path, AppRoutes.memberProfileFullFor(5));
      expect(profile.parent, AppRoutes.home);
    });

    test('only Home, Calls and Chats are shell destinations', () {
      for (final link in ['/home', '/calls', '/chats']) {
        expect(NotificationLinks.resolve(link).shell, isTrue, reason: link);
      }
      for (final link in [
        '/wallet',
        '/earnings',
        '/notifications',
        '/settings',
        '/host-plans',
        '/spotlight',
        '/referrals',
        '/chats/12',
        '/profile/5',
        '/unknown',
      ]) {
        expect(NotificationLinks.resolve(link).shell, isFalse, reason: link);
      }
    });

    test('anything else leads to the inbox', () {
      for (final link in [
        null,
        '',
        'home',
        '/unknown',
        '/chats/abc',
        '/chats/12/extra',
        '/profile/',
        '/profile/1?x=1',
        '//evil.test/home',
        'https://evil.test/home',
        'luvzy://open',
        '/safety/delete-account',
        '/login',
        '/../home',
      ]) {
        final destination = NotificationLinks.resolve(link);
        expect(destination.path, AppRoutes.notifications, reason: '$link');
        expect(destination.parent, isNull);
      }
    });
  });

  group('NotificationTaps', () {
    late _FakeSource source;
    late List<String> opened;
    late List<int> reported;
    late List<NotificationTapEvent> foreground;
    late bool signedIn;
    late NotificationTaps taps;

    setUp(() {
      source = _FakeSource();
      opened = [];
      reported = [];
      foreground = [];
      signedIn = true;
      taps = NotificationTaps(
        source: source,
        go: (path) => opened.add('go $path'),
        push: (path) => opened.add('push $path'),
        isSignedIn: () => signedIn,
        reportOpened: (id) async => reported.add(id),
        presentForeground: foreground.add,
        retryDelay: const Duration(milliseconds: 10),
        maxWait: const Duration(milliseconds: 100),
      );
    });

    tearDown(() => taps.dispose());

    test(
      'killed app: the launch tap opens its page and reports opened',
      () async {
        source.initial = _tap('/wallet');

        await taps.onSessionStarted(_session);
        await pumpEventQueue();

        expect(opened, ['go ${AppRoutes.wallet}']);
        expect(reported, [7]);
      },
    );

    test('background app: a later tap opens its page', () async {
      await taps.onSessionStarted(_session);
      source.emit(_tap('/calls', id: 9));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.calls}']);
      expect(reported, [9]);
    });

    test('a chat link opens Home first so Back works', () async {
      await taps.onSessionStarted(_session);
      source.emit(_tap('/chats/12'));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.home}', 'push /chats/12']);
    });

    group('while a call is active', () {
      late bool callActive;
      late NotificationTaps inCall;

      setUp(() {
        callActive = true;
        inCall = NotificationTaps(
          source: source,
          go: (path) => opened.add('go $path'),
          push: (path) => opened.add('push $path'),
          isSignedIn: () => true,
          isCallActive: () => callActive,
        );
        addTearDown(inCall.dispose);
      });

      test('a chat link only pushes, so the call page stays', () {
        inCall.open(_tap('/chats/12'));
        expect(opened, ['push /chats/12']);
      });

      test('a top-level link pushes instead of replacing the stack', () {
        inCall.open(_tap('/wallet'));
        expect(opened, ['push ${AppRoutes.wallet}']);
      });

      test('a shell destination does not navigate but is still reported', () {
        final reported = <int>[];
        final withReport = NotificationTaps(
          source: source,
          go: (path) => opened.add('go $path'),
          push: (path) => opened.add('push $path'),
          isSignedIn: () => true,
          isCallActive: () => true,
          reportOpened: (id) async => reported.add(id),
        );
        addTearDown(withReport.dispose);
        withReport.open(_tap('/home', id: 4));
        withReport.open(_tap('/calls', id: 5));
        withReport.open(_tap('/chats', id: 6));
        expect(opened, isEmpty);
        expect(reported, [4, 5, 6]);
      });

      group('with the phone locked', () {
        late NotificationTaps locked;
        var unlockAnswer = false;
        var unlockAsked = 0;

        setUp(() {
          unlockAnswer = false;
          unlockAsked = 0;
          locked = NotificationTaps(
            source: source,
            go: (path) => opened.add('go $path'),
            push: (path) => opened.add('push $path'),
            isSignedIn: () => true,
            isCallActive: () => callActive,
            requestUnlock: () async {
              unlockAsked++;
              return unlockAnswer;
            },
          );
          addTearDown(locked.dispose);
        });

        test('a cancelled unlock opens nothing', () async {
          locked.open(_tap('/chats/12'));
          await pumpEventQueue();
          expect(unlockAsked, 1);
          expect(opened, isEmpty);
        });

        test('an unlocked phone opens the page over the call', () async {
          unlockAnswer = true;
          locked.open(_tap('/wallet'));
          await pumpEventQueue();
          expect(opened, ['push ${AppRoutes.wallet}']);
        });

        test('no call: no unlock is asked', () async {
          callActive = false;
          locked.open(_tap('/wallet'));
          await pumpEventQueue();
          expect(unlockAsked, 0);
          expect(opened, ['go ${AppRoutes.wallet}']);
        });
      });

      test('once the call ends the tap replaces the stack again', () {
        callActive = false;
        inCall.open(_tap('/chats/12'));
        inCall.open(_tap('/wallet'));
        expect(opened, [
          'go ${AppRoutes.home}',
          'push /chats/12',
          'go ${AppRoutes.wallet}',
        ]);
      });
    });

    test('an unknown link opens the inbox, never a foreign route', () async {
      await taps.onSessionStarted(_session);
      source.emit(_tap('https://evil.test/'));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.notifications}']);
    });

    test('no inbox id: still navigates, nothing is reported', () async {
      await taps.onSessionStarted(_session);
      source.emit(_tap('/settings', id: null));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.settings}']);
      expect(reported, isEmpty);
    });

    test('a failing engagement report never blocks navigation', () async {
      final failing = NotificationTaps(
        source: source,
        go: (path) => opened.add('go $path'),
        push: (path) => opened.add('push $path'),
        isSignedIn: () => true,
        reportOpened: (id) async => throw StateError('offline'),
      );
      addTearDown(failing.dispose);

      await failing.onSessionStarted(_session);
      source.emit(_tap('/calls'));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.calls}']);
    });

    test('a tap before sign-in waits, then opens', () async {
      signedIn = false;
      source.initial = _tap('/wallet');
      await taps.onSessionStarted(_session);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(opened, isEmpty);

      signedIn = true;
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(opened, ['go ${AppRoutes.wallet}']);
    });

    test('a tap that never finds a session is dropped', () async {
      signedIn = false;
      source.initial = _tap('/wallet');
      await taps.onSessionStarted(_session);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      signedIn = true;
      await taps.onSessionStarted(_session);
      await pumpEventQueue();

      expect(opened, isEmpty);
    });

    test('sign-out drops a waiting tap', () async {
      signedIn = false;
      source.initial = _tap('/wallet');
      await taps.onSessionStarted(_session);
      await taps.onSessionEnded();
      signedIn = true;
      await Future<void>.delayed(const Duration(milliseconds: 40));

      expect(opened, isEmpty);
    });

    test('foreground messages are shown in-app, not navigated', () async {
      await taps.onSessionStarted(_session);
      source.emit(
        const NotificationTapEvent(
          foreground: true,
          link: '/calls',
          title: 'Missed call',
          body: 'You missed a call',
        ),
      );
      await pumpEventQueue();

      expect(foreground.single.title, 'Missed call');
      expect(opened, isEmpty);
    });

    test('tapping the in-app presentation opens the link', () async {
      taps.open(_tap('/notifications', id: 3));
      await pumpEventQueue();

      expect(opened, ['go ${AppRoutes.notifications}']);
      expect(reported, [3]);
    });
  });

  group('NotificationTapEvent.fromMap', () {
    test('parses a tap and a foreground message, ignores the rest', () {
      final tap = NotificationTapEvent.fromMap({
        'type': 'tap',
        'nid': '12',
        'link': '/calls',
      })!;
      expect(tap.foreground, isFalse);
      expect(tap.notificationId, 12);
      final foreground = NotificationTapEvent.fromMap({
        'type': 'foreground',
        'nid': '',
        'title': 'T',
        'body': 'B',
      })!;
      expect(foreground.foreground, isTrue);
      expect(foreground.notificationId, isNull);
      expect(NotificationTapEvent.fromMap({'type': 'other'}), isNull);
      expect(NotificationTapEvent.fromMap('x'), isNull);
    });
  });
}
