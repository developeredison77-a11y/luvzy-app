// Shell tests. Ports of the old LuvzyHeader / AppShell behaviour (no old test
// file covered them): balance in the header, the girl's presence dot, the
// notification badge and the bottom navigation with its selection rules.
import 'dart:async';
import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/discovery/discovery_module.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/chat/domain/entities/chat_activity.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_bloc.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_event.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/bloc/shell_state.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/pages/shell_page.dart';
import 'package:luvzy_app/modules/shell/shell/presentation/widgets/shell_tabs.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';
import 'package:luvzy_app/shared/widgets/tab_reselect_scope.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/profile/profile_kit.dart';
import '../../fakes/shell/shell_kit.dart';
import '../../fakes/support/module_test_kit.dart';

final _en = appText;

/// Routes under the shell (the tabs and a conversation) and full-screen
/// routes outside it, all stubs that name the page reached.
List<RouteBase> _routes(ShellBloc bloc, ActiveCallBloc calls) => [
  ShellRoute(
    builder: (context, state, child) => MultiBlocProvider(
      providers: [
        BlocProvider.value(value: bloc),
        BlocProvider.value(value: calls),
      ],
      child: ShellPage(location: state.uri.path, child: child),
    ),
    routes: [
      stubRoute(AppRoutes.home, 'page-home'),
      stubRoute(AppRoutes.explore, 'page-explore'),
      // The real legacy route: /discover redirects to Explore.
      ...const DiscoveryModule().shellRoutes().where(
        (r) => r is GoRoute && r.path == AppRoutes.discover,
      ),
      stubRoute(AppRoutes.calls, 'page-calls'),
      stubRoute(AppRoutes.chats, 'page-chats'),
      stubRoute(AppRoutes.thread, 'page-thread'),
      stubRoute(AppRoutes.memberProfile, 'page-member'),
      stubRoute(AppRoutes.myProfile, 'page-my-profile'),
    ],
  ),
  stubRoute(AppRoutes.wallet, 'page-wallet'),
  stubRoute(AppRoutes.notifications, 'page-notifications'),
  stubRoute(AppRoutes.earnings, 'page-earnings'),
];

class _Shell {
  _Shell(this.kit, this.shell, this.bloc, this.router);

  final ModuleTestKit kit;
  final ShellKit shell;
  final ShellBloc bloc;
  final GoRouter router;
}

Future<_Shell> _pump(
  WidgetTester tester, {
  String role = 'boy',
  String initial = AppRoutes.home,
  void Function(ShellKit shell)? setup,
  bool Function()? callInProgress,
  Stream<bool>? callInProgressChanges,
}) async {
  final kit = ModuleTestKit();
  final shell = ShellKit(kit, role: role);
  setup?.call(shell);
  final bloc = shell.bloc(
    callInProgress: callInProgress,
    callInProgressChanges: callInProgressChanges,
  )..add(const ShellStarted());
  final calls = CallHarness(role: role);
  addTearDown(() async {
    AppToast.dismiss();
    await calls.dispose();
    await bloc.close();
    await shell.dispose();
    await kit.dispose();
  });
  final router = await pumpRouted(
    tester,
    routes: _routes(bloc, calls.bloc),
    initial: initial,
    mediaAuth: shell.mediaAuth,
  );
  return _Shell(kit, shell, bloc, router);
}

/// Labels of the tabs the semantics tree reports as selected.
List<String> _selectedTabs(WidgetTester tester) => [
  for (final tab in shellTabs)
    // Tabs a role does not get (Discover for girls, Earnings for boys) are skipped.
    if (find.text(tab.label(_en)).evaluate().isNotEmpty &&
        tester
            .getSemantics(find.bySemanticsLabel(RegExp('^${tab.label(_en)}')))
            .getSemanticsData()
            .hasFlag(SemanticsFlag.isSelected))
      tab.label(_en),
];

void main() {
  group('tab selection', () {
    test('maps locations to tabs, nested paths included', () {
      expect(selectedShellTab(AppRoutes.home), 0);
      expect(selectedShellTab(AppRoutes.explore), 1);
      expect(selectedShellTab(AppRoutes.calls), 2);
      expect(selectedShellTab(AppRoutes.chats), 3);
      expect(selectedShellTab(AppRoutes.earnings), 4);
      // Discover is Explore; a member profile belongs to Discover, a conversation to Chats.
      expect(selectedShellTab(AppRoutes.memberProfileFor(7)), 1);
      expect(selectedShellTab(AppRoutes.threadFor(9)), 3);
      // Pages that are no tab select nothing.
      expect(selectedShellTab(AppRoutes.myProfile), -1);
      expect(selectedShellTab(AppRoutes.matches), -1);
    });

    testWidgets('a member profile highlights Discover only', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, role: 'boy', initial: AppRoutes.memberProfileFor(7));
      expect(_selectedTabs(tester), [_en.commonNavDiscover]);
      handle.dispose();
    });

    testWidgets('Explore and a member profile highlight Discover', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, role: 'boy', initial: AppRoutes.explore);
      expect(_selectedTabs(tester), [_en.commonNavDiscover]);
      handle.dispose();
    });

    testWidgets('girls have no Discover tab; boys keep it', (tester) async {
      await _pump(tester, role: 'girl');
      expect(find.text(_en.commonNavDiscover), findsNothing);
      expect(find.text(_en.commonNavHome), findsWidgets);
      expect(find.text(_en.commonNavEarnings), findsOneWidget);
    });

    testWidgets('boys keep the Discover tab', (tester) async {
      await _pump(tester, role: 'boy');
      expect(find.text(_en.commonNavDiscover), findsOneWidget);
    });

    testWidgets('tapping Home while on Home bumps the reselect scope', (
      tester,
    ) async {
      await _pump(tester, role: 'boy');
      ValueNotifier<int> scope() =>
          TabReselectScope.maybeOf(tester.element(find.text('page-home')))!;
      final reselects = scope();
      expect(reselects.value, 0);

      await tester.tap(find.text(_en.commonNavHome));
      await tester.pumpAndSettle();
      expect(reselects.value, 1);

      // Coming back from another tab is not a reselect.
      await tester.tap(find.text(_en.commonNavCalls));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.commonNavHome));
      await tester.pumpAndSettle();
      expect(reselects.value, 1);

      // Tapping another tab while on it never bumps Home's counter.
      await tester.tap(find.text(_en.commonNavCalls));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.commonNavCalls));
      await tester.pumpAndSettle();
      expect(reselects.value, 1);

      await tester.tap(find.text(_en.commonNavHome));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.commonNavHome));
      await tester.pumpAndSettle();
      expect(reselects.value, 2);
    });

    testWidgets('the Discover tab opens Explore', (tester) async {
      await _pump(tester, role: 'boy');
      await tester.tap(find.text(_en.commonNavDiscover));
      await tester.pumpAndSettle();
      expect(find.text('page-explore'), findsOneWidget);
    });

    testWidgets('legacy /discover lands on Explore', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, role: 'boy', initial: AppRoutes.discover);
      expect(find.text('page-explore'), findsOneWidget);
      expect(_selectedTabs(tester), [_en.commonNavDiscover]);
      handle.dispose();
    });

    testWidgets('a conversation highlights Chats and tabs navigate', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, role: 'girl', initial: AppRoutes.threadFor(9));
      expect(_selectedTabs(tester), [_en.commonNavChats]);
      expect(find.text('page-thread'), findsOneWidget);

      await tester.tap(find.text(_en.commonNavCalls));
      await tester.pumpAndSettle();
      expect(find.text('page-calls'), findsOneWidget);
      expect(_selectedTabs(tester), [_en.commonNavCalls]);

      await tester.tap(find.text(_en.commonNavEarnings));
      await tester.pumpAndSettle();
      expect(find.text('page-earnings'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('every tab is at least 48 dp tall', (tester) async {
      await _pump(tester, role: 'girl');
      for (final tab in shellTabs) {
        // Girls have no Discover tab.
        if (find.text(tab.label(_en)).evaluate().isEmpty) continue;
        final size = tester.getSize(
          find
              .ancestor(
                of: find.text(tab.label(_en)),
                matching: find.byType(InkWell),
              )
              .first,
        );
        expect(size.height, greaterThanOrEqualTo(48), reason: tab.route);
      }
    });
  });

  group('earnings tab', () {
    testWidgets('is hidden for a boy', (tester) async {
      await _pump(tester);
      expect(find.text(_en.commonNavHome), findsOneWidget);
      expect(find.text(_en.commonNavEarnings), findsNothing);
    });

    testWidgets('is shown for a girl', (tester) async {
      await _pump(tester, role: 'girl');
      expect(find.text(_en.commonNavEarnings), findsOneWidget);
    });
  });

  group('random call button in the navigation', () {
    // The same round button on every tab.
    final label = find.byKey(const ValueKey('sticky-random-call'));

    testWidgets('shows for a boy on home, explore, chats and my profile', (
      tester,
    ) async {
      for (final route in [
        AppRoutes.home,
        AppRoutes.explore,
        AppRoutes.chats,
        AppRoutes.myProfile,
      ]) {
        await _pump(tester, initial: route);
        expect(label, findsOneWidget, reason: route);
      }
    });

    testWidgets('is hidden for a girl', (tester) async {
      await _pump(tester, role: 'girl');
      expect(label, findsNothing);
    });

    testWidgets('shows on the calls tab too: it is part of the navigation', (
      tester,
    ) async {
      await _pump(tester, initial: AppRoutes.calls);
      expect(label, findsOneWidget);
    });

    testWidgets('hides while the keyboard is open', (tester) async {
      await _pump(tester);
      expect(label, findsOneWidget);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(label, findsNothing);
    });
  });

  group('boy header', () {
    testWidgets('shows the server balance and opens the wallet', (
      tester,
    ) async {
      final s = await _pump(tester);
      expect(find.text('🪙 610'), findsOneWidget);
      expect(s.kit.adapter.sent('GET', '/wallet'), hasLength(1));
      // No presence dot for boys.
      expect(find.byTooltip(_en.commonPresenceOnline), findsNothing);

      await tester.tap(find.text('🪙 610'));
      await tester.pumpAndSettle();
      expect(find.text('page-wallet'), findsOneWidget);
    });

    testWidgets('the Plus beside the balance opens Buy coins (the wallet)', (
      tester,
    ) async {
      await _pump(tester);
      final plus = find.byKey(const ValueKey('shell-buy-coins-plus'));
      expect(plus, findsOneWidget);
      // Right beside the balance, inside the same tap target.
      final coin = tester.getRect(find.text('🪙 610'));
      final plusRect = tester.getRect(plus);
      expect(plusRect.left - coin.right, inInclusiveRange(0, 12));
      expect((plusRect.center.dy - coin.center.dy).abs(), lessThan(2));
      // One button for screen readers: the balance, then what a tap does.
      expect(
        find.ancestor(
          of: plus,
          matching: find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                w.properties.button == true &&
                w.properties.label ==
                    '${_en.homeBalanceTitle}: 610, '
                        '${_en.settingsLinkWalletTitle}',
          ),
        ),
        findsOneWidget,
      );

      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.text('page-wallet'), findsOneWidget);
    });

    testWidgets('follows realtime wallet changes', (tester) async {
      final s = await _pump(tester);
      s.shell.balance = 700;
      s.kit.pushUpdate(['wallet']);
      await letRealtimeArrive(tester);
      expect(find.text('🪙 700'), findsOneWidget);
    });

    testWidgets('a call balance report sets the balance, a finished call '
        'reloads it', (tester) async {
      final s = await _pump(tester);
      s.shell.profile.callActivity.controller.add(
        const CallBalanceReported(120),
      );
      await tester.pumpAndSettle();
      expect(find.text('🪙 120'), findsOneWidget);

      s.shell.balance = 80;
      s.shell.profile.callActivity.controller.add(const CallFinished());
      await tester.pumpAndSettle();
      expect(find.text('🪙 80'), findsOneWidget);
    });

    testWidgets('coins spent in a chat reload the balance', (tester) async {
      final s = await _pump(tester);
      s.shell.balance = 590;
      s.shell.reportChat(const ChatCoinsSpent());
      await tester.pumpAndSettle();
      expect(find.text('🪙 590'), findsOneWidget);
    });

    testWidgets('an unknown balance shows a dash and a failed reload keeps '
        'the last value', (tester) async {
      final s = await _pump(tester, setup: (shell) => shell.failBalance = true);
      expect(find.text('🪙 —'), findsOneWidget);

      s.shell.failBalance = false;
      s.kit.pushUpdate(['wallet']);
      await letRealtimeArrive(tester);
      expect(find.text('🪙 610'), findsOneWidget);

      s.shell.failBalance = true;
      s.kit.pushUpdate(['wallet']);
      await letRealtimeArrive(tester);
      expect(find.text('🪙 610'), findsOneWidget);
    });
  });

  group('girl header', () {
    testWidgets('shows presence and no balance, and loads no wallet', (
      tester,
    ) async {
      final s = await _pump(tester, role: 'girl');
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      expect(find.textContaining('🪙'), findsNothing);
      expect(find.byKey(const ValueKey('shell-buy-coins-plus')), findsNothing);
      expect(s.kit.adapter.sent('GET', '/wallet'), isEmpty);
    });

    testWidgets('a server-side offline after missed calls flips the dot and '
        'shows the toast', (tester) async {
      final s = await _pump(tester, role: 'girl');
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      // The server sets her offline and tells the app over realtime.
      s.shell.online = false;
      s.kit.pushUpdate(['presence', 'account', 'host_auto_offline']);
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOffline), findsOneWidget);
      expect(find.byTooltip(_en.commonPresenceOnline), findsNothing);
      expect(find.text(_en.commonToastAutoOffline), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a socket reconnect neither flips the dot nor shows the '
        'auto-offline toast', (tester) async {
      final s = await _pump(tester, role: 'girl');
      s.kit.socket.reconnectedController.add(null);
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      expect(find.text(_en.commonToastAutoOffline), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('an offline from another source flips the dot without the '
        'missed-calls toast', (tester) async {
      final s = await _pump(tester, role: 'girl');
      s.shell.online = false;
      s.kit.pushUpdate(['presence', 'account']);
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOffline), findsOneWidget);
      expect(find.text(_en.commonToastAutoOffline), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('toggling sends PATCH /home/presence and flips the dot', (
      tester,
    ) async {
      final s = await _pump(tester, role: 'girl');
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      // Confirm in the dialog.
      await tester.tap(find.text(_en.presenceConfirmOfflineAction));
      await tester.pumpAndSettle();
      final sent = s.kit.adapter.sent('PATCH', '/home/presence').single;
      expect(sent.json, {'online': false});
      expect(find.byTooltip(_en.commonPresenceOffline), findsOneWidget);
      expect(find.byTooltip(_en.commonPresenceOnline), findsNothing);
      expect(find.text('You are offline now.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a call locks the switch: dimmed, tap toasts, no request', (
      tester,
    ) async {
      var inCall = false;
      final changes = StreamController<bool>.broadcast();
      addTearDown(changes.close);
      final s = await _pump(
        tester,
        role: 'girl',
        callInProgress: () => inCall,
        callInProgressChanges: changes.stream,
      );
      expect((s.bloc.state as ShellReady).presenceLocked, isFalse);

      inCall = true;
      changes.add(true);
      await tester.pump();
      await tester.pump();
      expect((s.bloc.state as ShellReady).presenceLocked, isTrue);

      await tester.tap(find.byTooltip(_en.presenceLockedInCallHint));
      await tester.pump();
      expect(find.text(_en.presenceLockedInCallToast), findsOneWidget);
      expect(find.text(_en.presenceConfirmOfflineTitle), findsNothing);
      expect(s.kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
      await settleToasts(tester);

      // A toggle that still gets through the bloc is refused there too.
      s.bloc.add(const ShellPresenceToggled(false));
      await tester.pump();
      await tester.pump();
      expect(s.kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
      expect((s.bloc.state as ShellReady).online, isTrue);
      await settleToasts(tester);

      inCall = false;
      changes.add(false);
      await tester.pump();
      await tester.pump();
      expect((s.bloc.state as ShellReady).presenceLocked, isFalse);
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
    });

    testWidgets('a server 409 presence_locked_in_call reverts and toasts', (
      tester,
    ) async {
      final s = await _pump(tester, role: 'girl');
      s.kit.adapter.reply('PATCH', '/home/presence', 409, {
        'message': 'Server text.',
        'code': 'presence_locked_in_call',
        'online': true,
      });
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_en.presenceConfirmOfflineAction));
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      expect(find.text(_en.presenceLockedInCallToast), findsOneWidget);
      expect(find.text(_en.errorsConflict), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('the toggle asks first; cancelling changes nothing', (
      tester,
    ) async {
      final s = await _pump(tester, role: 'girl');
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      expect(find.text(_en.presenceConfirmOfflineTitle), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(s.kit.adapter.sent('PATCH', '/home/presence'), isEmpty);
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
    });

    testWidgets('a refused change reverts the dot and shows a toast', (
      tester,
    ) async {
      final s = await _pump(
        tester,
        role: 'girl',
        setup: (shell) => shell.failPresence = true,
      );
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      // Confirm in the dialog.
      await tester.tap(find.text(_en.presenceConfirmOfflineAction));
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      expect(find.byTooltip(_en.commonPresenceOffline), findsNothing);
      expect(find.text('Presence is down.'), findsOneWidget);
      expect(s.shell.online, isTrue);
      await settleToasts(tester);
    });

    testWidgets('a throttled change (429) reverts the dot and can retry', (
      tester,
    ) async {
      final s = await _pump(tester, role: 'girl');
      s.shell.kit.adapter.reply('PATCH', '/home/presence', 429, {
        'message': 'Too Many Attempts.',
      });
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      // Confirm in the dialog.
      await tester.tap(find.text(_en.presenceConfirmOfflineAction));
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOnline), findsOneWidget);
      expect(find.byTooltip(_en.commonPresenceOffline), findsNothing);
      expect(find.text('Too Many Attempts.'), findsOneWidget);
      await settleToasts(tester);
      // Not stuck busy: the next tap goes out and flips the dot.
      s.shell.kit.adapter.reply('PATCH', '/home/presence', 200, {
        'online': false,
      });
      await tester.tap(find.byTooltip(_en.commonPresenceOnline));
      await tester.pumpAndSettle();
      // Confirm in the dialog.
      await tester.tap(find.text(_en.presenceConfirmOfflineAction));
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOffline), findsOneWidget);
      expect(s.shell.kit.adapter.sent('PATCH', '/home/presence'), hasLength(2));
      expect(find.text('You are offline now.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a presence set elsewhere updates the dot', (tester) async {
      final s = await _pump(tester, role: 'girl');
      // Another screen (Home, Settings, My profile) sets the presence.
      await tester.runAsync(
        () => s.shell.profile.repository.setPresence(false),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip(_en.commonPresenceOffline), findsOneWidget);
    });
  });

  group('badges', () {
    testWidgets('notification badge follows realtime changes', (tester) async {
      final s = await _pump(
        tester,
        setup: (shell) => shell.unreadNotifications = 7,
      );
      expect(find.text('7'), findsOneWidget);
      s.shell.unreadNotifications = 9;
      s.kit.pushUpdate(['notifications']);
      await letRealtimeArrive(tester);
      expect(find.text('9'), findsOneWidget);
      s.shell.unreadNotifications = 0;
      s.kit.pushUpdate(['notifications']);
      await letRealtimeArrive(tester);
      expect(find.text('9'), findsNothing);

      await tester.tap(find.byTooltip(_en.commonNavNotifications));
      await tester.pumpAndSettle();
      expect(find.text('page-notifications'), findsOneWidget);
    });

    testWidgets('the unread count follows realtime changes and read '
        'receipts, and the navigation shows no count', (tester) async {
      final s = await _pump(tester, setup: (shell) => shell.unreadChats = 5);
      int unread() => (s.bloc.state as ShellReady).unreadChats;
      expect(unread(), 5);
      expect(find.text('5'), findsNothing, reason: 'no badge on Chats');

      // The member read two messages here: the count drops at once.
      s.shell.reportChat(const ChatMessagesRead(2));
      await tester.pumpAndSettle();
      expect(unread(), 3);

      // A server update replaces the local count.
      s.shell.unreadChats = 8;
      s.kit.pushUpdate(['chat']);
      await letRealtimeArrive(tester);
      expect(unread(), 8);

      // Never below zero.
      s.shell.reportChat(const ChatMessagesRead(20));
      await tester.pumpAndSettle();
      expect(unread(), 0);
      expect(find.text('8'), findsNothing);
    });
  });

  group('profile that failed at start', () {
    // The account answers 500 until [up] is true, then a boy's profile.
    void serveProfile(ModuleTestKit kit, bool Function() up) {
      kit.adapter.on('GET', '/auth/me', (_) {
        if (!up()) return FakeResponse.json(500, {'message': 'Boom.'});
        final json = accountJson(role: 'boy');
        (json['user']! as Map<String, Object?>)['photo'] = null;
        return FakeResponse.json(200, json);
      });
    }

    testWidgets('the header keeps the My profile avatar while it is not '
        'loaded, and gains the role actions on recovery', (tester) async {
      var up = false;
      final s = await _pump(
        tester,
        setup: (shell) => serveProfile(shell.kit, () => up),
      );
      expect(s.bloc.state, isA<ShellInitial>());
      expect(find.byIcon(Icons.person_rounded), findsOneWidget);
      expect(find.textContaining('🪙'), findsNothing);
      await tester.tap(find.byIcon(Icons.person_rounded));
      await tester.pumpAndSettle();
      expect(find.text('page-my-profile'), findsOneWidget);

      up = true;
      s.kit.pushUpdate(['notifications']);
      await letRealtimeArrive(tester);
      expect(s.bloc.state, isA<ShellReady>());
      expect(find.text('🪙 610'), findsOneWidget);
    });

    group('bloc', () {
      late ModuleTestKit kit;
      late ShellKit shell;
      late ShellBloc bloc;
      var up = false;

      setUp(() {
        up = false;
        kit = ModuleTestKit();
        shell = ShellKit(kit);
        serveProfile(kit, () => up);
        bloc = shell.bloc();
      });
      tearDown(() async {
        await bloc.close();
        await shell.dispose();
        await kit.dispose();
      });

      Future<void> startFailed() async {
        final initial = bloc.stream.firstWhere(
          (s) => s is ShellInitial && s.unreadNotifications == 2,
        );
        bloc.add(const ShellStarted());
        await initial;
        // No role is known, so the balance was never requested.
        expect(kit.adapter.sent('GET', '/wallet'), isEmpty);
      }

      test('a notifications refresh reloads the profile and the boy '
          'balance', () async {
        await startFailed();
        up = true;
        final ready = bloc.stream.firstWhere(
          (s) => s is ShellReady && s.balance == 610,
        );
        kit.pushUpdate(['notifications']);
        final state = await ready as ShellReady;
        expect(state.role, 'boy');
        expect(state.unreadNotifications, 2);
        expect(kit.adapter.sent('GET', '/wallet'), hasLength(1));
      });

      test('a chats refresh reloads the profile and the boy balance', () async {
        await startFailed();
        up = true;
        shell.unreadChats = 6;
        final ready = bloc.stream.firstWhere(
          (s) => s is ShellReady && s.balance == 610 && s.unreadChats == 6,
        );
        kit.pushUpdate(['chat']);
        expect(((await ready) as ShellReady).role, 'boy');
      });

      test('a refresh while the profile still fails keeps the badge '
          'working and retries next time', () async {
        await startFailed();
        shell.unreadNotifications = 4;
        final badge = bloc.stream.firstWhere(
          (s) => s is ShellInitial && s.unreadNotifications == 4,
        );
        kit.pushUpdate(['notifications']);
        await badge;
        expect(bloc.state, isA<ShellInitial>());

        up = true;
        final ready = bloc.stream.firstWhere(
          (s) => s is ShellReady && s.unreadNotifications == 4,
        );
        kit.pushUpdate(['notifications']);
        expect(await ready, isA<ShellReady>());
      });
    });
  });

  group('stale chat count', () {
    test('an unread count that resolves after a read receipt does not '
        'overwrite the decremented badge', () async {
      final kit = ModuleTestKit();
      final shell = ShellKit(kit);
      final bloc = shell.bloc();
      addTearDown(() async {
        await bloc.close();
        await shell.dispose();
        await kit.dispose();
      });
      bloc.add(const ShellStarted());
      await bloc.stream.firstWhere(
        (s) => s is ShellReady && s.unreadChats == 3,
      );

      // The next unread-count request is held open until released.
      final arrived = Completer<void>();
      final release = Completer<void>();
      kit.adapter.on('GET', '/chat/unread-count', (_) async {
        if (!arrived.isCompleted) arrived.complete();
        await release.future;
        return FakeResponse.json(200, {'unread_count': 3});
      });
      kit.pushUpdate(['chat']);
      await arrived.future.timeout(const Duration(seconds: 5));

      // The member reads a message while that count is on its way.
      final states = <ShellState>[];
      final sub = bloc.stream.listen(states.add);
      addTearDown(sub.cancel);
      final decremented = bloc.stream.firstWhere(
        (s) => s is ShellReady && s.unreadChats == 2,
      );
      shell.reportChat(const ChatMessagesRead(1));
      await decremented;

      // The stale count is answered; a later notifications round trip is
      // the marker that everything before it was processed.
      release.complete();
      shell.unreadNotifications = 9;
      final marker = bloc.stream.firstWhere(
        (s) => s is ShellReady && s.unreadNotifications == 9,
      );
      kit.pushUpdate(['notifications']);
      final last = await marker as ShellReady;
      expect(last.unreadChats, 2);
      expect(
        states.whereType<ShellReady>().map((s) => s.unreadChats),
        everyElement(2),
      );
    });
  });

  group('ShellBloc', () {
    late ModuleTestKit kit;
    late ShellKit shell;
    late ShellBloc bloc;

    setUp(() {
      kit = ModuleTestKit();
      shell = ShellKit(kit, role: 'girl');
      bloc = shell.bloc();
    });

    tearDown(() async {
      await bloc.close();
      await shell.dispose();
      await kit.dispose();
    });

    test(
      'a failed profile keeps the initial state, a refresh recovers',
      () async {
        var fail = true;
        kit.adapter.on('GET', '/auth/me', (_) {
          if (fail) return FakeResponse.json(500, {'message': 'Boom.'});
          return FakeResponse.json(200, {
            'user': {
              'id': 1,
              'name': 'Asha Rao',
              'email': null,
              'profile_type': 'girl',
              'date_of_birth': '1998-04-02',
              'city': 'Mumbai',
              'photo': null,
              'notifications_enabled': true,
            },
          });
        });
        bloc.add(const ShellStarted());
        // The badge still loads without a profile.
        final initial =
            await bloc.stream.firstWhere(
                  (s) => s is ShellInitial && s.unreadNotifications == 2,
                )
                as ShellInitial;
        expect(initial.unreadNotifications, 2);
        fail = false;
        bloc.add(const ShellProfileRefreshRequested());
        final ready =
            await bloc.stream.firstWhere((s) => s is ShellReady) as ShellReady;
        expect(ready.role, 'girl');
        expect(ready.unreadNotifications, 2);
      },
    );

    test('an approved profile photo reaches the header on the realtime '
        'profile hint, with the new versioned URL', () async {
      var photo =
          'https://api.test/api/v1/home/profiles/1/photo?v=aaaaaaaaaaaa';
      kit.adapter.on(
        'GET',
        '/auth/me',
        (_) => FakeResponse.json(200, {
          'user': {
            'id': 1,
            'name': 'Asha Rao',
            'email': null,
            'profile_type': 'girl',
            'date_of_birth': '1998-04-02',
            'city': 'Mumbai',
            'photo': photo,
            'notifications_enabled': true,
          },
        }),
      );
      bloc.add(const ShellStarted());
      final first =
          await bloc.stream.firstWhere(
                (s) => s is ShellReady && s.photoUrl == photo,
              )
              as ShellReady;
      expect(first.photoUrl, endsWith('v=aaaaaaaaaaaa'));

      photo = 'https://api.test/api/v1/home/profiles/1/photo?v=bbbbbbbbbbbb';
      final updated = bloc.stream.firstWhere(
        (s) => s is ShellReady && s.photoUrl == photo,
      );
      kit.pushUpdate(['profile', 'account']);
      expect(
        ((await updated) as ShellReady).photoUrl,
        endsWith('bbbbbbbbbbbb'),
      );
    });

    test(
      'the presence toggle goes busy, then applies the server value',
      () async {
        bloc.add(const ShellStarted());
        await bloc.stream.firstWhere(
          (s) => s is ShellReady && s.unreadChats == 3,
        );
        final states = <ShellState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(const ShellPresenceToggled(false));
        await bloc.stream.firstWhere(
          (s) => s is ShellReady && !s.online && !s.presenceBusy,
        );
        await sub.cancel();
        expect(states.first, isA<ShellReady>());
        expect((states.first as ShellReady).presenceBusy, isTrue);
        expect((states.first as ShellReady).online, isFalse);
      },
    );

    test('a socket reconnect does not emit ShellAutoOffline', () async {
      bloc.add(const ShellStarted());
      await bloc.stream.firstWhere(
        (s) => s is ShellReady && s.unreadChats == 3,
      );
      final states = <ShellState>[];
      final sub = bloc.stream.listen(states.add);
      kit.socket.reconnectedController.add(null);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await sub.cancel();
      expect(states.whereType<ShellAutoOffline>(), isEmpty);
    });

    test(
      'an auto-offline report emits ShellAutoOffline with the switch off',
      () async {
        bloc.add(const ShellStarted());
        await bloc.stream.firstWhere(
          (s) => s is ShellReady && s.unreadChats == 3,
        );
        expect((bloc.state as ShellReady).online, isTrue);
        shell.online = false;
        kit.pushUpdate(['presence', 'host_auto_offline']);
        final state =
            await bloc.stream.firstWhere((s) => s is ShellAutoOffline)
                as ShellAutoOffline;
        expect(state.online, isFalse);
      },
    );

    test(
      'a refused change emits ShellPresenceFailed with the old value',
      () async {
        shell.failPresence = true;
        bloc.add(const ShellStarted());
        await bloc.stream.firstWhere(
          (s) => s is ShellReady && s.unreadChats == 3,
        );
        bloc.add(const ShellPresenceToggled(false));
        final failed =
            await bloc.stream.firstWhere((s) => s is ShellPresenceFailed)
                as ShellPresenceFailed;
        expect(failed.online, isTrue);
        expect(failed.presenceBusy, isFalse);
        expect(failed.failure.serverMessage, 'Presence is down.');
      },
    );
  });
}
