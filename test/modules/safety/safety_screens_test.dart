import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/modules/safety/block/presentation/widgets/block_member_sheet.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_bloc.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/bloc/blocked_event.dart';
import 'package:luvzy_app/modules/safety/blocked/presentation/pages/blocked_page.dart';
import 'package:luvzy_app/modules/safety/delete_account/presentation/bloc/delete_account_bloc.dart';
import 'package:luvzy_app/modules/safety/delete_account/presentation/pages/delete_account_page.dart';
import 'package:luvzy_app/modules/safety/domain/entities/blocked_member.dart';
import 'package:luvzy_app/modules/safety/domain/entities/member_report.dart';
import 'package:luvzy_app/modules/safety/report/presentation/widgets/report_member_sheet.dart';
import 'package:luvzy_app/modules/safety/safety_center/presentation/pages/safety_center_page.dart';

import '../../fakes/core/fake_http_adapter.dart';
import '../../fakes/safety/safety_kit.dart';
import '../../fakes/support/module_test_kit.dart';
import '../../helpers/field_error_finders.dart';
import '../../helpers/pump_app.dart';

void main() {
  late ModuleTestKit kit;
  late SafetyKit safety;

  setUp(() {
    kit = ModuleTestKit();
    safety = SafetyKit(kit);
  });

  tearDown(() => kit.dispose());

  Future<void> pumpBlocked(WidgetTester tester) async {
    useTallScreen(tester);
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

  group('blocked profiles', () {
    testWidgets('lists blocked members and unblocks one', (tester) async {
      kit.adapter
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          blockedPageJson([
            blockedJson(42, 'Asha'),
            blockedJson(43, 'Ravi', age: null),
          ]),
        )
        ..reply('DELETE', '/safety/blocked/42', 200, {'active': false});
      await pumpBlocked(tester);
      expect(find.text('Asha, 27 · blocked'), findsOneWidget);
      expect(find.text('Ravi · blocked'), findsOneWidget);
      expect(find.text('No blocked profiles'), findsNothing);
      expect(find.textContaining('Fictional'), findsNothing);
      expect(find.textContaining('simulated'), findsNothing);
      expect(find.textContaining('locally'), findsNothing);

      await tester.tap(find.text('Unblock').first);
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('DELETE', '/safety/blocked/42'), hasLength(1));
      expect(find.text('Asha, 27 · blocked'), findsNothing);
      expect(find.text('Ravi · blocked'), findsOneWidget);
      expect(find.text('Asha unblocked.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('shows the empty state', (tester) async {
      kit.adapter.reply('GET', '/safety/blocked', 200, blockedPageJson([]));
      await pumpBlocked(tester);
      expect(find.text('No blocked profiles'), findsOneWidget);
      expect(
        find.text('Profiles you block are hidden from your discovery.'),
        findsOneWidget,
      );
    });

    testWidgets('shows the error state and retries', (tester) async {
      var attempts = 0;
      kit.adapter.on('GET', '/safety/blocked', (_) {
        attempts++;
        return attempts == 1
            ? FakeResponse.json(500, {'message': 'Boom.'})
            : FakeResponse.json(
                200,
                blockedPageJson([blockedJson(42, 'Asha')]),
              );
      });
      await pumpBlocked(tester);
      expect(find.text('Blocked profiles unavailable'), findsOneWidget);
      expect(find.text('Boom.'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Asha, 27 · blocked'), findsOneWidget);
      expect(find.text('Blocked profiles unavailable'), findsNothing);
    });

    testWidgets('loads the next page while scrolling, with no Load more', (
      tester,
    ) async {
      kit.adapter.on('GET', '/safety/blocked', (request) {
        return request.uri.queryParameters['page'] == '2'
            ? FakeResponse.json(
                200,
                blockedPageJson(
                  [blockedJson(99, 'Last one')],
                  page: 2,
                  last: 2,
                  total: 21,
                ),
              )
            : FakeResponse.json(
                200,
                blockedPageJson(blockedRange(1, 20), last: 2, total: 21),
              );
      });
      await pumpBlocked(tester);
      expect(find.text('Load more'), findsNothing);
      await tester.scrollUntilVisible(find.text('Last one, 27 · blocked'), 300);
      await tester.pumpAndSettle();
      expect(find.text('Last one, 27 · blocked'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
      expect(
        kit.adapter
            .sent('GET', '/safety/blocked')
            .map((r) => r.uri.queryParameters['page']),
        ['1', '2'],
      );
    });

    testWidgets('a messages-only block is labelled and unblocked as such', (
      tester,
    ) async {
      kit.adapter
        ..reply(
          'GET',
          '/safety/blocked',
          200,
          blockedPageJson([blockedJson(8, 'Kiran', scope: 'chat')]),
        )
        ..reply('DELETE', '/safety/blocked/8', 200, {'active': false});
      await pumpBlocked(tester);
      expect(find.text('Messages only'), findsOneWidget);
      await tester.tap(find.text('Unblock'));
      await tester.pumpAndSettle();
      expect(
        kit.adapter.sent('DELETE', '/safety/blocked/8').single.uri.query,
        'scope=chat',
      );
      expect(find.text('Kiran unblocked.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a realtime update refreshes the page', (tester) async {
      var calls = 0;
      kit.adapter.on('GET', '/safety/blocked', (_) {
        calls++;
        return FakeResponse.json(
          200,
          blockedPageJson([if (calls == 1) blockedJson(7, 'Mira')]),
        );
      });
      await pumpBlocked(tester);
      expect(find.text('Mira, 27 · blocked'), findsOneWidget);
      kit.pushUpdate(['safety']);
      await letRealtimeArriveUntil(
        tester,
        () => find.text('No blocked profiles').evaluate().isNotEmpty,
      );
      expect(find.text('Mira, 27 · blocked'), findsNothing);
      expect(find.text('No blocked profiles'), findsOneWidget);
    });
  });

  testWidgets('the safety center links to blocked profiles and deletion', (
    tester,
  ) async {
    useTallScreen(tester);
    await pumpRouted(
      tester,
      initial: AppRoutes.safety,
      mediaAuth: safety.mediaAuth,
      routes: [
        GoRoute(
          path: AppRoutes.safety,
          builder: (context, state) => const SafetyCenterPage(),
        ),
        stubRoute(AppRoutes.blocked, 'blocked page'),
        stubRoute(AppRoutes.deleteAccount, 'delete page'),
        stubRoute(AppRoutes.help, 'help page'),
      ],
    );
    expect(find.text('Report or block anyone'), findsOneWidget);
    await tester.tap(find.text('Blocked profiles'));
    await tester.pumpAndSettle();
    expect(find.text('blocked page'), findsOneWidget);
  });

  group('report sheet', () {
    late ReportOutcome? outcome;

    Future<void> openSheet(WidgetTester tester, {ReportTarget? target}) async {
      outcome = null;
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => outcome = await showReportMemberSheet(
              context,
              bloc: safety.reportBloc(),
              target: target ?? const ReportTarget(userId: 7, name: 'Mira'),
            ),
            child: const Text('open'),
          ),
        ),
        mediaAuth: safety.mediaAuth,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    /// The sheet scrolls: brings [finder] into view, then taps it.
    Future<void> tapShown(WidgetTester tester, Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
    }

    testWidgets('reports a member with category, details and block', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 17, 'status': 'open'},
        'duplicate': false,
        'blocked': true,
      });
      await openSheet(tester);
      expect(find.text('Report this profile'), findsOneWidget);
      expect(find.textContaining('demo'), findsNothing);
      // Nothing can be sent before a category is chosen.
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/safety/reports'), isEmpty);

      await tapShown(tester, find.text('Harassment'));
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextField, 'Details (optional)'),
        'Rude messages',
      );
      await tapShown(tester, find.text('Also block Mira'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();

      expect(kit.adapter.sent('POST', '/safety/reports').single.json, {
        'user_id': 7,
        'category': 'harassment',
        'details': 'Rude messages',
        'block': true,
      });
      expect(
        find.text(
          'Report sent. Thank you for helping keep LUVZY safe. Mira was blocked.',
        ),
        findsOneWidget,
      );
      // The caller learns the member is blocked (and leaves the page).
      expect(outcome, const ReportOutcome(duplicate: false, blocked: true));
      expect(find.text('Report this profile'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a repeated report says it was already reported', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 200, {
        'data': {'id': 17, 'status': 'open'},
        'duplicate': true,
        'blocked': false,
      });
      await openSheet(tester);
      await tapShown(tester, find.text('Spam'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You already reported this profile. Our team is reviewing it.',
        ),
        findsOneWidget,
      );
      // Not blocked, so the caller stays on the profile.
      expect(outcome, const ReportOutcome(duplicate: true, blocked: false));
      await settleToasts(tester);
    });

    testWidgets('a refused report (429) shows the message and stays open', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 429, {
        'message': 'Too Many Attempts.',
      });
      await openSheet(tester);
      await tapShown(tester, find.text('Something else'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(
        find.text('Too many attempts. Please wait a moment and try again.'),
        findsOneWidget,
      );
      expect(find.text('Report this profile'), findsOneWidget);
      expect(outcome, isNull);
      await settleToasts(tester);
    });

    testWidgets('a 422 on details shows under the field, editing clears it', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'details': ['The details field must not be greater than 1000.'],
        },
      });
      await openSheet(tester);
      await tapShown(tester, find.text('Spam'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();

      final details = find.widgetWithText(TextField, 'Details (optional)');
      const message = 'The details field must not be greater than 1000.';
      // One match: under the field, not also as a toast.
      expect(find.text(message), findsOneWidget);
      expect(fieldErrorText(tester, details), message);
      expect(find.text('Report this profile'), findsOneWidget);

      await tester.enterText(details, 'shorter');
      await tester.pump();
      expect(find.text(message), findsNothing);
      expect(fieldErrorText(tester, details), isNull);
      await settleToasts(tester);
    });

    testWidgets('a 422 on category shows under the reasons, not a toast', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'category': ['Choose a reason for your report.'],
        },
      });
      await openSheet(tester);
      await tapShown(tester, find.text('Spam'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a reason for your report.'), findsOneWidget);

      await tapShown(tester, find.text('Harassment'));
      await tester.pump();
      expect(find.text('Choose a reason for your report.'), findsNothing);
      await settleToasts(tester);
    });

    testWidgets('a chat report blocks messages only and attaches messages', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 4},
        'duplicate': false,
        'blocked': true,
      });
      await openSheet(
        tester,
        target: const ReportTarget(
          userId: 9,
          name: 'Kiran',
          blockScope: BlockScope.chat,
          conversationId: 55,
          messageIds: [101],
        ),
      );
      await tapShown(tester, find.text('Impersonation'));
      await tapShown(tester, find.text('Also block Kiran'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/safety/reports').single.json, {
        'user_id': 9,
        'category': 'impersonation',
        'block': true,
        'block_scope': 'chat',
        'conversation_id': 55,
        'message_ids': [101],
      });
      await settleToasts(tester);
    });

    testWidgets('groups child safety reasons and sends the source', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/safety/reports', 201, {
        'data': {'id': 5},
        'duplicate': false,
        'blocked': false,
      });
      await openSheet(
        tester,
        target: const ReportTarget(
          userId: 7,
          name: 'Mira',
          source: ReportSource.call,
          callId: 31,
        ),
      );
      for (final label in [
        'Offline meeting or payment request',
        'Other serious safety concern',
        'Child safety',
        'If someone is in immediate danger, contact local emergency services.',
        'Minor involved',
        'Suspected child exploitation',
        'Child sexual abuse material',
        'Grooming or solicitation',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      await tapShown(tester, find.text('Minor involved'));
      await tester.pump();
      await tapShown(tester, find.text('Send report'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/safety/reports').single.json, {
        'user_id': 7,
        'category': 'minor_involved',
        'source': 'call',
        'call_id': 31,
      });
      await settleToasts(tester);
    });
  });

  group('block sheet', () {
    testWidgets('blocks messages only when chosen', (tester) async {
      kit.adapter.reply('POST', '/safety/blocked', 200, {
        'blocked': 'chat',
        'user_id': 9,
      });
      BlockScope? result;
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showBlockMemberSheet(
              context,
              bloc: safety.blockBloc(),
              target: const BlockTarget(
                userId: 9,
                name: 'Kiran',
                allowMessagesOnly: true,
              ),
            ),
            child: const Text('open'),
          ),
        ),
        mediaAuth: safety.mediaAuth,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Block Kiran?'), findsOneWidget);
      await tester.tap(find.text('Block messages only'));
      await tester.pump();
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/safety/blocked').single.json, {
        'user_id': 9,
        'scope': 'chat',
      });
      expect(result, BlockScope.chat);
      expect(find.text('Messages from Kiran are blocked.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('a failed block keeps the sheet open', (tester) async {
      kit.adapter.reply('POST', '/safety/blocked', 404, {});
      await pumpApp(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showBlockMemberSheet(
              context,
              bloc: safety.blockBloc(),
              target: const BlockTarget(userId: 9, name: 'Kiran'),
            ),
            child: const Text('open'),
          ),
        ),
        mediaAuth: safety.mediaAuth,
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text('Block messages only'), findsNothing);
      await tester.tap(find.text('Block'));
      await tester.pumpAndSettle();
      expect(kit.adapter.sent('POST', '/safety/blocked').single.json, {
        'user_id': 9,
        'scope': 'all',
      });
      expect(find.text('That could not be found.'), findsOneWidget);
      expect(find.text('Block Kiran?'), findsOneWidget);
      await settleToasts(tester);
    });
  });

  group('delete account', () {
    late RecordingAccountClosedHandler handler;

    Future<void> pumpDelete(
      WidgetTester tester, {
      Locale locale = const Locale('en'),
    }) async {
      handler = RecordingAccountClosedHandler();
      final closing = SafetyKit(kit, onClosed: handler);
      useTallScreen(tester);
      await pumpRouted(
        tester,
        initial: AppRoutes.safety,
        mediaAuth: closing.mediaAuth,
        locale: locale,
        routes: [
          GoRoute(
            path: AppRoutes.safety,
            builder: (context, state) => TextButton(
              onPressed: () => context.push(AppRoutes.deleteAccount),
              child: const Text('open delete'),
            ),
          ),
          GoRoute(
            path: AppRoutes.deleteAccount,
            builder: (context, state) => BlocProvider<DeleteAccountBloc>(
              create: (_) => closing.deleteAccountBloc(),
              child: const DeleteAccountPage(),
            ),
          ),
          stubRoute(AppRoutes.welcome, 'welcome page'),
        ],
      );
      await tester.tap(find.text('open delete'));
      await tester.pumpAndSettle();
    }

    Finder confirm() => find.widgetWithText(FilledButton, 'Delete account');

    testWidgets('needs DELETE typed, then closes the account', (tester) async {
      kit.adapter.reply('POST', '/account/deletion', 200, {
        'message': 'Your account has been closed.',
        'data': {'closed_at': '2026-11-19T06:30:00.000000Z'},
      });
      await pumpDelete(tester);
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm()).onPressed, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, 'Type DELETE to confirm'),
        'delete',
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(confirm()).onPressed, isNull);

      await tester.enterText(
        find.widgetWithText(TextField, 'Type DELETE to confirm'),
        'DELETE',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Reason (optional)'),
        'Moving on',
      );
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(kit.adapter.sent('POST', '/account/deletion').single.json, {
        'confirmation': 'DELETE',
        'reason': 'Moving on',
      });
      expect(kit.tokens.token, isNull);
      expect(handler.notices, ['Your account has been closed.']);
      expect(find.text('welcome page'), findsOneWidget);
      expect(find.text('Your account has been closed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('its own pushed session end does not cut the page short', (
      tester,
    ) async {
      final signals = <SessionSignal>[];
      final subscription = kit.api.sessionSignals.listen(signals.add);
      addTearDown(subscription.cancel);
      kit.adapter.on('POST', '/account/deletion', (_) {
        unawaited(kit.api.expireSession(code: 'account_inactive'));
        return FakeResponse.json(200, {
          'message': 'Your account has been closed.',
        });
      });
      await pumpDelete(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Type DELETE to confirm'),
        'DELETE',
      );
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();

      expect(signals, isEmpty);
      expect(handler.notices, ['Your account has been closed.']);
      expect(find.text('welcome page'), findsOneWidget);
      expect(find.text('Your account has been closed.'), findsOneWidget);
      await settleToasts(tester);
    });

    testWidgets('shows the 422 message and stays signed in', (tester) async {
      kit.adapter.reply('POST', '/account/deletion', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'account': ['Finish your call before closing your account.'],
        },
      });
      await pumpDelete(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Type DELETE to confirm'),
        'DELETE',
      );
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(
        find.text('Finish your call before closing your account.'),
        findsOneWidget,
      );
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(tester.widget<FilledButton>(confirm()).onPressed, isNotNull);
      expect(kit.tokens.token, 'test-token');
      expect(handler.notices, isEmpty);
    });

    testWidgets('editing the confirmation clears the message about it', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/account/deletion', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'confirmation': ['Type DELETE exactly.'],
        },
      });
      await pumpDelete(tester);
      final confirmation = find.widgetWithText(
        TextField,
        'Type DELETE to confirm',
      );
      await tester.enterText(confirmation, 'DELETE');
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      expect(find.text('Type DELETE exactly.'), findsOneWidget);

      await tester.enterText(confirmation, 'DELETE ');
      await tester.pump();
      expect(find.text('Type DELETE exactly.'), findsNothing);
      expect(fieldErrorText(tester, confirmation), isNull);
    });

    testWidgets('a reason edit keeps the message about the account', (
      tester,
    ) async {
      kit.adapter.reply('POST', '/account/deletion', 422, {
        'message': 'The given data was invalid.',
        'errors': {
          'account': ['Finish your call before closing your account.'],
        },
      });
      await pumpDelete(tester);
      await tester.enterText(
        find.widgetWithText(TextField, 'Type DELETE to confirm'),
        'DELETE',
      );
      await tester.pump();
      await tester.tap(confirm());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Reason (optional)'),
        'Moving on',
      );
      await tester.pump();
      expect(
        find.text('Finish your call before closing your account.'),
        findsOneWidget,
      );
    });

    testWidgets('cancel leaves the account alone', (tester) async {
      await pumpDelete(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your account?'), findsNothing);
      expect(find.text('open delete'), findsOneWidget);
      expect(kit.adapter.sent('POST', '/account/deletion'), isEmpty);
    });

    testWidgets('renders in English for a non-English locale', (tester) async {
      await pumpDelete(tester, locale: const Locale('ml'));
      expect(find.text('Delete your account?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(find.byType(FilledButton), findsOneWidget);
    });
  });
}
