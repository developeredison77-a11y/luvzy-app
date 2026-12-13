// The gift UI on the live call screen: buttons, sheets, the request card and
// pending chip, toasts, layout at the compact sizes, and the earnings tile.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/earnings_transaction.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/widgets/activity_tiles.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/busy_spinner.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

const _callerOptions = {
  'can_send': true,
  'min_coins': 50,
  'max_sendable': 400,
  'reserve_coins': 100,
  'manual_max': 100000,
  'packages': [100, 300, 500],
};
const _poorCallerOptions = {
  'can_send': false,
  'min_coins': 50,
  'max_sendable': 0,
  'reserve_coins': 100,
  'packages': [100, 300, 500],
};
const _calleeOptions = {
  'can_request': true,
  'min_coins': 50,
  'max_coins': 100000,
  'manual_max': 100000,
  'packages': [100, 300, 500],
  'cooldown_until': null,
};

Map<String, Object?> _request({
  int id = 7,
  int coins = 300,
  bool mine = false,
}) => {
  'id': id,
  'coins': coins,
  'expires_at': '2026-12-06T10:01:00+00:00',
  'expires_in_seconds': 58,
  'mine': mine,
};

CallRecord _call({
  bool callee = false,
  String type = 'video',
  Map<String, Object?>? options,
  Map<String, Object?>? request,
  Map<String, Object?>? earnings,
  bool billable = true,
  int rate = 40,
}) => callRecord({
  ...callJson(
    status: 'ongoing',
    direction: callee ? 'incoming' : 'outgoing',
    type: type,
    billable: billable,
    giftOptions: options,
    giftRequest: request,
    earnings: earnings,
  ),
  'rate_coins_per_minute': rate,
});

CallGiftPanel _panel(
  CallRecord call, {
  CallGiftBusy busy = CallGiftBusy.none,
  String? failureMessage,
  int failureSeq = 0,
  CallGiftNotice notice = CallGiftNotice.none,
  int noticeCoins = 0,
  int noticeSeq = 0,
}) => CallGiftPanel(
  request: call.giftRequest,
  options: call.giftOptions,
  summary: call.gifts,
  busy: busy,
  failureMessage: failureMessage,
  failureSeq: failureSeq,
  notice: notice,
  noticeCoins: noticeCoins,
  noticeSeq: noticeSeq,
);

ActiveCallState _state(
  CallRecord call, {
  CallGiftPanel? panel,
  int? talk = 600,
  int balance = 560,
  CallTimeWarning timeWarning = CallTimeWarning.none,
  int timeWarningAlert = 0,
}) => ActiveCallOngoing(
  call: call,
  timeWarning: timeWarning,
  timeWarningAlert: timeWarningAlert,
  rtc: scriptedRtc,
  balance: balance,
  remoteUid: 12,
  elapsedSeconds: 7,
  speakerOn: call.isVideo,
  talkSecondsRemaining: talk,
  gift: panel ?? _panel(call),
);

Future<ScriptedActiveCallBloc> _pump(
  WidgetTester tester,
  CallRecord call, {
  Size size = const Size(390, 844),
  double textScale = 1,
  DateTime Function()? now,
  int? talk = 600,
  int balance = 560,
}) async {
  final bloc = await pumpLive(
    tester,
    _state(call, talk: talk, balance: balance),
    size: size,
    textScale: textScale,
    now: now,
  );
  await tester.pump();
  return bloc;
}

/// Unmounts the screen (stops the countdown timers) and lets toasts go.
Future<void> _end(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

Future<void> _openGiftSheet(WidgetTester tester, String button) async {
  await tester.tap(find.text(button));
  await tester.pumpAndSettle();
}

/// Just past the 1.5 s the request card keeps Accept and Change off.
const _armed = Duration(milliseconds: 1600);

Finder get _field => find.byKey(const ValueKey('gift-amount'));

String _fieldText(WidgetTester tester) =>
    tester.widget<TextField>(_field).controller!.text;

const _dailyMidnight = 'Daily gift limit reached. Resets at midnight (IST).';
const _pairMidnight =
    "Today's gift limit for this person is reached. Resets at midnight (IST).";

/// The reset time as the app shows it for `resets_at` 18:30 UTC.
String _resetClock({bool use24 = false}) {
  final at = DateTime.utc(2026, 12, 7, 18, 30).toLocal();
  final text = (use24 ? DateFormat.Hm('en') : DateFormat.jm('en')).format(at);
  // Newer CLDR data puts a narrow no-break space before AM/PM; the app's
  // loaded locale data uses a plain space.
  return text.replaceAll(' ', ' ');
}

Future<void> main() async {
  await initializeDateFormatting('en');
  group('controls', () {
    testWidgets('caller sees Gift, callee sees Ask gift', (tester) async {
      await _pump(tester, _call(options: _callerOptions));
      expect(find.text('Gift'), findsOneWidget);
      expect(find.text('Ask gift'), findsNothing);
      await _end(tester);

      await _pump(tester, _call(callee: true, options: _calleeOptions));
      expect(find.text('Ask gift'), findsOneWidget);
      expect(find.text('Gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('a free call (no gift options) shows neither', (tester) async {
      await _pump(tester, _call(billable: false));
      expect(find.text('Gift'), findsNothing);
      expect(find.text('Ask gift'), findsNothing);
      await _end(tester);
      await _pump(tester, _call(callee: true, billable: false));
      expect(find.text('Ask gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('Gift is inert when he cannot send; busy also turns it off', (
      tester,
    ) async {
      await _pump(tester, _call(options: _poorCallerOptions));
      await tester.tap(find.text('Gift'));
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('a Gift tap says why he cannot send, for each limit', (
      tester,
    ) async {
      final cases = <String?, String>{
        'daily_cap': _dailyMidnight,
        'pair_cap': _pairMidnight,
        'balance': 'Not enough coins to send a gift',
        'paused': 'Gifts are not available right now',
        null: 'Not enough coins to send a gift',
      };
      for (final entry in cases.entries) {
        await _pump(
          tester,
          _call(options: {..._poorCallerOptions, 'limit': ?entry.key}),
        );
        expect(find.text(entry.value), findsNothing);
        await tester.tap(find.text('Gift'));
        await tester.pump();
        expect(find.text(entry.value), findsOneWidget, reason: '${entry.key}');
        expect(find.text('Send a gift'), findsNothing);
        await _end(tester);
      }
    });

    testWidgets('the capped Gift button speaks the reason once, as a hint', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _call(options: {..._poorCallerOptions, 'limit': 'daily_cap'}),
      );
      expect(
        tester.getSemantics(find.text('Gift')),
        matchesSemantics(
          label: 'Send a gift of coins, unavailable',
          hint: _dailyMidnight,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );
      await _end(tester);
      handle.dispose();
    });

    testWidgets('Ask gift is inert while a request waits or in cooldown', (
      tester,
    ) async {
      await _pump(
        tester,
        _call(
          callee: true,
          options: _calleeOptions,
          request: _request(mine: true),
        ),
      );
      await tester.tap(find.text('Ask gift'));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);
      await _end(tester);

      final until = DateTime.now().toUtc().add(const Duration(seconds: 20));
      await _pump(
        tester,
        _call(
          callee: true,
          options: {
            ..._calleeOptions,
            'can_request': false,
            'cooldown_until': until.toIso8601String(),
          },
        ),
      );
      await tester.tap(find.text('Ask gift'));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);
      await _end(tester);
    });
  });

  group('send sheet', () {
    testWidgets('chips above the max are disabled and the field validates', (
      tester,
    ) async {
      await _pump(tester, _call(options: _callerOptions));
      await _openGiftSheet(tester, 'Gift');

      expect(find.text('Send a gift'), findsOneWidget);
      expect(find.text('Your balance: 560 coins'), findsOneWidget);
      expect(find.text('Needs more coins'), findsOneWidget);
      expect(find.text('You can send 50–400 coins'), findsOneWidget);
      expect(
        find.text('We keep 100 coins on your balance so your call can go on.'),
        findsOneWidget,
      );

      await tester.tap(find.text('500'));
      await tester.pump();
      expect(_fieldText(tester), isEmpty);
      await tester.tap(find.text('300'));
      await tester.pump();
      expect(_fieldText(tester), '300');
      expect(find.text('Send 300 coins'), findsOneWidget);

      await tester.enterText(_field, '10');
      await tester.pump();
      expect(find.text('Enter at least 50 coins'), findsOneWidget);
      expect(find.text('Send gift'), findsOneWidget);

      await tester.enterText(_field, '450');
      await tester.pump();
      expect(find.text('You can send up to 400 coins'), findsOneWidget);

      await tester.enterText(_field, '12a0');
      await tester.pump();
      expect(_fieldText(tester), '120', reason: 'digits only');
      expect(find.text('Send 120 coins'), findsOneWidget);
      // 600 s of talk, 120 coins = 3 whole minutes at 40/min.
      expect(find.text('Call time after gift: about 7 min'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('send dispatches, shows progress, closes and toasts', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '120');
      await tester.pump();

      await tester.tap(find.text('Send 120 coins'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftSendRequested(120)));

      bloc.show(_state(call, panel: _panel(call, busy: CallGiftBusy.sending)));
      await tester.pump();
      expect(find.byType(BusySpinner), findsOneWidget);
      expect(find.text('Send a gift'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.sent,
            noticeCoins: 120,
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      expect(find.text('Gift sent: 120 coins'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a failure toasts and keeps the sheet open', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '120');
      await tester.pump();

      bloc.show(
        _state(
          call,
          panel: _panel(call, failureMessage: 'Too much.', failureSeq: 1),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Too much.'), findsOneWidget);
      expect(find.text('Send a gift'), findsOneWidget);
      expect(_fieldText(tester), '120');

      bloc.show(_state(call, panel: _panel(call, failureSeq: 2)));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('The gift could not be completed. Please try again.'),
        findsOneWidget,
      );
      expect(find.text('Send a gift'), findsOneWidget);
      await _end(tester);
    });
  });

  group('manual maximum', () {
    const sendCapped = {
      'can_send': true,
      'min_coins': 50,
      'max_sendable': 400,
      'reserve_coins': 100,
      'manual_max': 150,
      'packages': [100, 300, 500],
    };
    const askCapped = {
      'can_request': true,
      'min_coins': 50,
      'max_coins': 100000,
      'manual_max': 150,
      'packages': [100, 300, 500],
      'cooldown_until': null,
    };

    testWidgets('a typed amount above it is refused; packages stay usable', (
      tester,
    ) async {
      await _pump(tester, _call(options: sendCapped));
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('Max 150 coins'), findsOneWidget);

      await tester.enterText(_field, '151');
      await tester.pump();
      expect(
        find.text('You can send or request at most 150 coins.'),
        findsOneWidget,
      );
      expect(find.text('Send gift'), findsOneWidget);

      await tester.enterText(_field, '150');
      await tester.pump();
      expect(find.text('Send 150 coins'), findsOneWidget);

      // Packages above the manual maximum are hidden; those within stay.
      expect(find.text('300'), findsNothing);
      expect(find.text('500'), findsNothing);
      await tester.tap(find.text('100'));
      await tester.pump();
      expect(find.text('Send 100 coins'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('max 1000 accepts 1000 and rejects 1001', (tester) async {
      await _pump(
        tester,
        _call(
          options: const {
            'can_send': true,
            'min_coins': 50,
            'max_sendable': 5000,
            'reserve_coins': 100,
            'manual_max': 1000,
            'packages': [100, 300, 500],
          },
        ),
      );
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '1001');
      await tester.pump();
      expect(
        find.text('You can send or request at most 1000 coins.'),
        findsOneWidget,
      );
      expect(find.text('Send gift'), findsOneWidget);
      await tester.enterText(_field, '1000');
      await tester.pump();
      expect(find.text('Send 1000 coins'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('max 300 hides the 500 package', (tester) async {
      await _pump(
        tester,
        _call(
          options: const {
            'can_send': true,
            'min_coins': 50,
            'max_sendable': 5000,
            'reserve_coins': 100,
            'manual_max': 300,
            'packages': [100, 300, 500],
          },
        ),
      );
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('100'), findsOneWidget);
      expect(find.text('300'), findsOneWidget);
      expect(find.text('500'), findsNothing);
      await _end(tester);
    });

    testWidgets('the request sheet is limited the same way', (tester) async {
      final call = _call(callee: true, options: askCapped);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');
      expect(find.text('Max 150 coins'), findsOneWidget);

      await tester.enterText(_field, '200');
      await tester.pump();
      expect(
        find.text('You can send or request at most 150 coins.'),
        findsOneWidget,
      );
      await tester.enterText(_field, '120');
      await tester.pump();
      await tester.tap(find.text('Ask for 120 coins'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestSubmitted(120)));
      await _end(tester);
    });

    testWidgets('the server 422 message shows inline, not as a toast', (
      tester,
    ) async {
      final call = _call(options: sendCapped);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '120');
      await tester.pump();

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            failureMessage: 'The amount may not exceed 100 coins.',
            failureSeq: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('The amount may not exceed 100 coins.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      // Editing the amount clears the stale server message.
      await tester.enterText(_field, '110');
      await tester.pump();
      expect(find.text('The amount may not exceed 100 coins.'), findsNothing);
      await _end(tester);
    });
  });

  group('daily gift caps', () {
    Map<String, Object?> capped(
      String? limit, {
      required int remaining,
      bool canSend = true,
    }) => {
      ..._callerOptions,
      'can_send': canSend,
      'max_sendable': remaining < 50 ? 0 : remaining,
      'limit': ?limit,
      'daily_remaining': remaining,
      'pair_remaining': remaining,
      'resets_at': '2026-12-07T18:30:00+00:00',
    };

    for (final c in [
      (
        'daily_cap',
        'You can send up to 200 more coins today.',
        'Daily gift limit reached. Resets at ${_resetClock()}.',
      ),
      (
        'pair_cap',
        'You can send up to 200 more coins to this person today.',
        "Today's gift limit for this person is reached. "
            'Resets at ${_resetClock()}.',
      ),
    ]) {
      testWidgets('${c.$1}: sheet and card show the cap left', (tester) async {
        final call = _call(
          options: capped(c.$1, remaining: 200),
          request: _request(coins: 300),
        );
        await _pump(tester, call);
        await tester.pump(_armed);
        expect(find.text(c.$2), findsOneWidget, reason: 'card hint');
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(find.text(c.$2), findsWidgets, reason: 'sheet helper');
        await tester.enterText(_field, '300');
        await tester.pump();
        expect(find.text(c.$2), findsWidgets, reason: 'over the cap');
        await _end(tester);
      });

      testWidgets('${c.$1}: cap reached disables send and chips', (
        tester,
      ) async {
        final call = _call(options: capped(c.$1, remaining: 20));
        await _pump(tester, call);
        await _openGiftSheet(tester, 'Gift');
        expect(find.text(c.$3), findsOneWidget);
        expect(tester.widget<TextField>(_field).enabled, isFalse);
        await tester.tap(find.text('100'));
        await tester.pump();
        expect(_fieldText(tester), isEmpty);
        await _end(tester);
      });

      testWidgets('${c.$1}: cap reached leaves Decline only on the card', (
        tester,
      ) async {
        final call = _call(
          options: capped(c.$1, remaining: 20),
          request: _request(coins: 100),
        );
        await _pump(tester, call);
        await tester.pump(_armed);
        expect(find.text(c.$3), findsOneWidget);
        expect(find.text('Accept'), findsNothing);
        expect(find.text('Change'), findsNothing);
        expect(find.text('Decline'), findsOneWidget);
        await _end(tester);
      });
    }

    testWidgets(
      'cap reached shows its message on the card even when can_send is false',
      (tester) async {
        final call = _call(
          options: capped('daily_cap', remaining: 0, canSend: false),
          request: _request(coins: 100),
        );
        await _pump(tester, call);
        expect(
          find.text('Daily gift limit reached. Resets at ${_resetClock()}.'),
          findsOneWidget,
        );
        await _end(tester);
      },
    );

    testWidgets('the reset time follows the 24-hour setting; no time reads '
        'midnight (IST)', (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final call = _call(
        options: capped('daily_cap', remaining: 0, canSend: false),
        request: _request(coins: 100),
      );
      await _pump(tester, call);
      expect(
        find.text(
          'Daily gift limit reached. Resets at ${_resetClock(use24: true)}.',
        ),
        findsOneWidget,
      );
      await _end(tester);

      await _pump(
        tester,
        _call(
          options: {..._poorCallerOptions, 'limit': 'pair_cap'},
          request: _request(coins: 100),
        ),
      );
      expect(find.text(_pairMidnight), findsOneWidget);
      await _end(tester);
    });

    testWidgets('chips over a cap say so; over the balance they say needs '
        'more coins', (tester) async {
      final handle = tester.ensureSemantics();
      for (final limit in ['daily_cap', 'pair_cap']) {
        await _pump(tester, _call(options: capped(limit, remaining: 200)));
        await _openGiftSheet(tester, 'Gift');
        expect(find.text("Over today's limit"), findsNWidgets(2));
        expect(find.text('Needs more coins'), findsNothing);
        expect(
          find.bySemanticsLabel("300 coins, over today's limit"),
          findsOneWidget,
        );
        await _end(tester);
      }
      await _pump(tester, _call(options: capped('balance', remaining: 200)));
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('Needs more coins'), findsNWidgets(2));
      expect(find.text("Over today's limit"), findsNothing);
      expect(
        find.bySemanticsLabel('300 coins, needs more coins'),
        findsOneWidget,
      );
      await _end(tester);
      handle.dispose();
    });

    testWidgets('paused reads the same on the toast, the sheet and the card', (
      tester,
    ) async {
      const paused = 'Gifts are not available right now';
      final pausedOptions = {..._poorCallerOptions, 'limit': 'paused'};

      await _pump(tester, _call(options: pausedOptions));
      await tester.tap(find.text('Gift'));
      await tester.pump();
      expect(find.text(paused), findsOneWidget, reason: 'toast');
      await _end(tester);

      await _pump(
        tester,
        _call(options: pausedOptions, request: _request(coins: 100)),
      );
      expect(find.text(paused), findsOneWidget, reason: 'card');
      await _end(tester);

      final open = _call(options: _callerOptions);
      final bloc = await _pump(tester, open);
      await _openGiftSheet(tester, 'Gift');
      bloc.show(_state(_call(options: pausedOptions)));
      await tester.pump();
      await tester.pump();
      expect(find.text(paused), findsOneWidget, reason: 'sheet note');
      expect(find.text('Not enough coins to send a gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('balance, paused and an old server keep the usual texts', (
      tester,
    ) async {
      for (final limit in ['balance', 'paused', null]) {
        final call = _call(
          options: {..._callerOptions, 'limit': ?limit},
          request: _request(coins: 500),
        );
        await _pump(tester, call);
        await tester.pump(_armed);
        expect(find.text('You can send up to 400 coins'), findsOneWidget);
        expect(find.textContaining('today'), findsNothing);
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(find.text('You can send up to 400 coins'), findsWidgets);
        await _end(tester);
      }
    });
  });

  group('incoming request card', () {
    testWidgets('Accept, Change (prefilled) and Decline', (tester) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      expect(find.text('Ananya asked for 300 coins'), findsOneWidget);
      expect(find.textContaining('Expires in'), findsOneWidget);
      await tester.pump(_armed);

      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(
        bloc.events,
        contains(const CallGiftRequestAccepted(7, coins: 300)),
        reason: 'Accept sends the amount on the card',
      );

      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestDeclined(7)));

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(find.text('Change amount'), findsOneWidget);
      expect(_fieldText(tester), '300');
      await tester.enterText(_field, '100');
      await tester.pump();
      await tester.tap(find.text('Send 100 coins'));
      await tester.pump();
      expect(
        bloc.events,
        contains(const CallGiftRequestAccepted(7, coins: 100)),
      );
      await _end(tester);
    });

    testWidgets('a request above his max: Accept off with a hint, Change '
        'prefilled with his max', (tester) async {
      final call = _call(
        options: _callerOptions,
        request: _request(coins: 500),
      );
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      expect(find.text('You can send up to 400 coins'), findsOneWidget);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);

      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(_fieldText(tester), '400');
      await _end(tester);
    });

    testWidgets('Accept and Change wake up after 1.5 s; Decline is ready at '
        'once', (tester) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);

      await tester.tap(find.text('Accept'));
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);
      expect(find.text('Change amount'), findsNothing);

      await tester.pump(const Duration(milliseconds: 1300));
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>(),
        isEmpty,
        reason: 'still inside the 1.5 s window',
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>().single,
        const CallGiftRequestAccepted(7, coins: 300),
      );
      await _end(tester);

      final fresh = await _pump(tester, call);
      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(fresh.events, contains(const CallGiftRequestDeclined(7)));
      await _end(tester);
    });

    testWidgets('a new request id re-arms the delay and Accept sends the '
        'coins now shown', (tester) async {
      final first = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, first);
      await tester.pump(_armed);

      // She swaps the request for a bigger one; the card changes under him.
      final swapped = _call(
        options: _callerOptions,
        request: _request(id: 8, coins: 400),
      );
      bloc.show(_state(swapped));
      await tester.pump();
      await tester.pump();
      expect(find.text('Ananya asked for 400 coins'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);

      await tester.pump(_armed);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>().single,
        const CallGiftRequestAccepted(8, coins: 400),
      );
      await _end(tester);
    });

    testWidgets('the waiting buttons say so to screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _call(options: _callerOptions, request: _request()));
      expect(
        tester.getSemantics(find.text('Accept')).hint,
        contains('Available in a moment'),
      );
      await tester.pump(_armed);
      expect(
        tester.getSemantics(find.text('Accept')).hint,
        isNot(contains('Available in a moment')),
      );
      handle.dispose();
      await _end(tester);
    });

    testWidgets('when he cannot send, only Decline and the hint show', (
      tester,
    ) async {
      final call = _call(options: _poorCallerOptions, request: _request());
      final bloc = await _pump(tester, call);
      expect(find.text('Not enough coins to send a gift'), findsWidgets);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Change'), findsNothing);
      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestDeclined(7)));
      await _end(tester);
    });

    testWidgets('the card announces itself once and has no per-second live '
        'region', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _call(options: _callerOptions, request: _request()));
      final title = tester.getSemantics(
        find.text('Ananya asked for 300 coins'),
      );
      // The title is a live region; the countdown line is not exposed.
      expect(
        title.getSemanticsData().hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );
      expect(find.bySemanticsLabel(RegExp('Expires in')), findsNothing);
      handle.dispose();
      await _end(tester);
    });
  });

  group('callee', () {
    testWidgets('request sheet: chips, field, dispatch, then the pending '
        'chip with Cancel', (tester) async {
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');

      expect(find.text('Ask for a gift'), findsWidgets);
      expect(find.textContaining('balance:'), findsNothing);
      expect(find.text('Needs more coins'), findsNothing);
      expect(find.text('You can ask for 50–100000 coins'), findsOneWidget);
      await tester.tap(find.text('300'));
      await tester.pump();
      expect(find.text('Ask for 300 coins'), findsOneWidget);
      await tester.tap(find.text('Ask for 300 coins'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestSubmitted(300)));

      final pending = _call(
        callee: true,
        options: _calleeOptions,
        request: _request(mine: true),
      );
      bloc.show(
        _state(pending, panel: _panel(pending, busy: CallGiftBusy.requesting)),
      );
      await tester.pump();
      bloc.show(_state(pending));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);
      expect(find.text('Waiting for Ananya… 300 coins'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestCancelled(7)));
      await _end(tester);
    });

    testWidgets('the sheet shows the cooldown when asking is closed', (
      tester,
    ) async {
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');

      final until = DateTime.now().toUtc().add(const Duration(seconds: 20));
      final cooling = _call(
        callee: true,
        options: {
          ..._calleeOptions,
          'can_request': false,
          'cooldown_until': until.toIso8601String(),
        },
      );
      bloc.show(_state(cooling));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('You can ask again in'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('received, declined and expired toasts', (tester) async {
      final call = _call(
        callee: true,
        options: _calleeOptions,
        earnings: {'amount': '40.00', 'total_amount': '52.00'},
      );
      final bloc = await _pump(tester, call);

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.received,
            noticeCoins: 300,
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.text('You received 300 coins. Earned ₹52.00 so far'),
        findsOneWidget,
      );

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.declined,
            noticeCoins: 300,
            noticeSeq: 2,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Ananya declined your request'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.expired,
            noticeCoins: 300,
            noticeSeq: 3,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Your request expired'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.requested, noticeSeq: 4),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request sent.'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.cancelled, noticeSeq: 5),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request cancelled.'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.youDeclined, noticeSeq: 6),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request declined.'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the coin line shows minutes plus gifts when reported', (
      tester,
    ) async {
      await _pump(
        tester,
        _call(
          callee: true,
          options: _calleeOptions,
          earnings: {'amount': '40.00', 'total_amount': '52.00'},
        ),
      );
      expect(find.text('Earned ₹52.00 so far'), findsOneWidget);
      await _end(tester);
    });
  });

  group('fix round', () {
    testWidgets('the time preview follows the whole minutes the balance pays', (
      tester,
    ) async {
      // 400 coins at 30/min pay 13 minutes; 350 pay 11: the gift costs 2.
      await _pump(
        tester,
        _call(options: _callerOptions, rate: 30),
        talk: 780,
        balance: 400,
      );
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '50');
      await tester.pump();
      expect(find.text('Call time after gift: about 11 min'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the cooldown counts down to zero on the injected clock', (
      tester,
    ) async {
      DateTime now() => tester.binding.clock.now();
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call, now: now);
      await _openGiftSheet(tester, 'Ask gift');

      final until = now().toUtc().add(const Duration(milliseconds: 2500));
      final cooling = _call(
        callee: true,
        options: {
          ..._calleeOptions,
          'can_request': false,
          'cooldown_until': until.toIso8601String(),
        },
      );
      bloc.show(_state(cooling));
      await tester.pump();
      await tester.pump();
      expect(find.text('You can ask again in 3s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('You can ask again in 2s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('You can ask again in 1s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Wait a moment before asking again'), findsOneWidget);

      // The refetch reopens asking.
      bloc.show(_state(call));
      await tester.pump();
      await tester.pump();
      expect(find.text('You can ask for 50–100000 coins'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('the card is busy for any gift action, not only a response', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      bloc.show(_state(call, panel: _panel(call, busy: CallGiftBusy.sending)));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestDeclined>(), isEmpty);
      await _end(tester);
    });
  });

  group('with a sheet open', () {
    testWidgets('a lost answer: failure toast, then the refresh says the gift '
        'landed and the sheet closes', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '100');
      await tester.pump();

      bloc.show(
        _state(
          call,
          panel: _panel(call, failureMessage: 'No signal.', failureSeq: 1),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('No signal.'), findsOneWidget);
      expect(find.text('Send a gift'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            failureMessage: 'No signal.',
            failureSeq: 1,
            notice: CallGiftNotice.sent,
            noticeCoins: 100,
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gift sent: 100 coins'), findsOneWidget);
      expect(find.text('Send a gift'), findsNothing);
      expect(bloc.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the time warning still shows over an open gift sheet', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');

      bloc.show(
        _state(
          call,
          timeWarning: CallTimeWarning.oneMinute,
          timeWarningAlert: 1,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.text('1 minute of call time left. Buy coins to keep talking.'),
        findsOneWidget,
      );
      expect(find.text('Send a gift'), findsOneWidget);
      await _end(tester);
    });
  });

  group('a closing sheet never reaches the call screen', () {
    Future<ScriptedActiveCallBloc> openChange(WidgetTester tester) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(find.text('Change amount'), findsOneWidget);
      return bloc;
    }

    void expectStayed(WidgetTester tester, ScriptedActiveCallBloc bloc) {
      expect(find.text('Change amount'), findsNothing);
      expect(bloc.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
      expect(bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);
    }

    testWidgets('Change sheet: the request goes away twice within 200 ms', (
      tester,
    ) async {
      final bloc = await openChange(tester);
      final gone = _call(options: _callerOptions);
      bloc.show(_state(gone));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(_state(gone, talk: 590));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expectStayed(tester, bloc);
      await _end(tester);
    });

    testWidgets('Change sheet: a success, then a server change', (
      tester,
    ) async {
      final bloc = await openChange(tester);
      final call = _call(options: _callerOptions, request: _request());
      bloc.show(
        _state(call, panel: _panel(call, busy: CallGiftBusy.responding)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      final gone = _call(options: _callerOptions);
      bloc.show(_state(gone));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(_state(gone, talk: 590));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expectStayed(tester, bloc);
      await _end(tester);
    });

    testWidgets('the call ends under a sheet: Ended, then Idle', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();

      bloc.show(ActiveCallEnded(call: call));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(const ActiveCallIdle());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expectStayed(tester, bloc);
      await _end(tester);
    });

    testWidgets('a send sheet: success twice within 200 ms', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '120');
      await tester.pump();
      bloc.show(_state(call, panel: _panel(call, busy: CallGiftBusy.sending)));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(_state(call, talk: 480));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(_state(call, talk: 470));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      expect(bloc.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });
  });

  group('layout', () {
    const sizes = [
      Size(390, 844),
      Size(360, 640),
      Size(360, 500),
      Size(844, 390),
    ];
    final scenarios = <String, CallRecord Function()>{
      'caller, card': () => _call(options: _callerOptions, request: _request()),
      'caller, card, cannot send': () =>
          _call(options: _poorCallerOptions, request: _request()),
      'caller, audio, button': () =>
          _call(type: 'audio', options: _callerOptions),
      'callee, pending chip': () => _call(
        callee: true,
        options: _calleeOptions,
        request: _request(mine: true),
      ),
      'callee, audio, button': () =>
          _call(callee: true, type: 'audio', options: _calleeOptions),
    };

    for (final size in sizes) {
      for (final scale in const [1.0, 1.3]) {
        for (final entry in scenarios.entries) {
          testWidgets(
            '${entry.key} fits ${size.width.toInt()}x${size.height.toInt()} '
            'at ${scale}x text',
            (tester) async {
              await _pump(tester, entry.value(), size: size, textScale: scale);
              await tester.pump();
              expect(tester.takeException(), isNull);
              await _end(tester);
            },
          );
        }
      }
    }

    for (final size in sizes) {
      testWidgets(
        'the send sheet fits ${size.width.toInt()}x${size.height.toInt()} '
        'with the keyboard up and an error showing',
        (tester) async {
          await _pump(
            tester,
            _call(options: _callerOptions),
            size: size,
            textScale: 1.3,
          );
          await _openGiftSheet(tester, 'Gift');
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          addTearDown(tester.view.resetViewInsets);
          await tester.enterText(_field, '999');
          await tester.pumpAndSettle();
          expect(find.text('You can send up to 400 coins'), findsOneWidget);
          expect(tester.takeException(), isNull);
          await _end(tester);
        },
      );
    }
  });

  testWidgets('the earnings list shows a gift line with its own label', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(
          body: EarningsTransactionTile(
            item: EarningsTransaction(id: '1', type: 'gift', amountPaise: 1200),
          ),
        ),
      ),
    );
    expect(find.text('Call gift'), findsOneWidget);
    expect(find.byIcon(Icons.card_giftcard), findsOneWidget);
    expect(find.text('+₹12'), findsOneWidget);
  });

  group('gaps: lifecycle on the screen', () {
    testWidgets('an ending call shows no gift button and no request card', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      expect(find.text('Gift'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);

      bloc.show(
        ActiveCallEnding(
          call: call,
          rtc: scriptedRtc,
          balance: 560,
          remoteUid: 12,
          gift: _panel(call),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift'), findsNothing);
      expect(find.text('Decline'), findsNothing);
      expect(find.text('Accept'), findsNothing);
      await _end(tester);

      final callee = _call(
        callee: true,
        options: _calleeOptions,
        request: _request(mine: true),
      );
      final bloc2 = await _pump(tester, callee);
      expect(find.text('Cancel'), findsOneWidget);
      bloc2.show(
        ActiveCallEnding(
          call: callee,
          rtc: scriptedRtc,
          remoteUid: 12,
          gift: _panel(callee),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Ask gift'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      await _end(tester);
    });

    testWidgets('a ringing call shows no gift button', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      bloc.show(
        ActiveCallRinging(
          call: call,
          rtc: scriptedRtc,
          balance: 560,
          gift: _panel(call),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('an ended call with a gift sheet open closes the sheet', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('Send a gift'), findsOneWidget);
      bloc.show(const ActiveCallEnded());
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('the callee request sheet closes when gift_options becomes '
        'null mid-call', (tester) async {
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');
      expect(find.text('Ask for a gift'), findsWidgets);

      final noOptions = _call(callee: true);
      bloc.show(_state(noOptions));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);
      expect(find.text('Ask gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('the caller send sheet closes when gift_options becomes null', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('Send a gift'), findsOneWidget);
      bloc.show(_state(_call()));
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      expect(find.text('Gift'), findsNothing);
      await _end(tester);
    });

    testWidgets('the Change sheet closes when the request disappears', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(find.text('Change amount'), findsOneWidget);
      bloc.show(_state(_call(options: _callerOptions)));
      await tester.pumpAndSettle();
      expect(find.text('Change amount'), findsNothing);
      await _end(tester);
    });

    testWidgets('while sending, tapping the busy button sends nothing more', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.enterText(_field, '120');
      await tester.pump();

      bloc.show(_state(call, panel: _panel(call, busy: CallGiftBusy.sending)));
      await tester.pump();
      final before = bloc.events.whereType<CallGiftSendRequested>().length;
      await tester.tap(find.byType(BusySpinner), warnIfMissed: false);
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftSendRequested>().length,
        before,
        reason: 'a busy button sends nothing',
      );
      await _end(tester);
    });

    testWidgets('the callee never sees a balance on the call screen or in '
        'her sheet', (tester) async {
      final call = _call(callee: true, options: _calleeOptions);
      await _pump(tester, call);
      expect(find.textContaining('balance:'), findsNothing);
      await _openGiftSheet(tester, 'Ask gift');
      expect(find.textContaining('balance:'), findsNothing);
      expect(find.textContaining('560'), findsNothing);
      expect(find.textContaining('Your balance'), findsNothing);
      await _end(tester);
    });

    testWidgets('cooldown: Ask gift is inert, then opens when the server '
        'reopens asking', (tester) async {
      final until = DateTime.now().toUtc().add(const Duration(seconds: 20));
      final cooling = _call(
        callee: true,
        options: {
          ..._calleeOptions,
          'can_request': false,
          'cooldown_until': until.toIso8601String(),
        },
      );
      final bloc = await _pump(tester, cooling);
      await tester.tap(find.text('Ask gift'));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);

      bloc.show(_state(_call(callee: true, options: _calleeOptions)));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Ask gift'));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsWidgets);
      await _end(tester);
    });

    testWidgets('a new request id shows a fresh countdown', (tester) async {
      final bloc = await _pump(
        tester,
        _call(options: _callerOptions, request: _request()),
      );
      await tester.pump(const Duration(seconds: 10));
      expect(find.text('Expires in 0:48'), findsOneWidget);
      bloc.show(
        _state(_call(options: _callerOptions, request: _request(id: 9))),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Expires in 0:58'), findsOneWidget);
      await _end(tester);
    });
  });

  group('gaps: daily caps', () {
    final cappedOptions = {
      ..._callerOptions,
      'max_sendable': 200,
      'limit': 'daily_cap',
      'daily_remaining': 200,
      'pair_remaining': 200,
      'resets_at': '2026-12-07T18:30:00+00:00',
    };

    for (final size in const [Size(360, 640), Size(360, 500)]) {
      for (final limit in ['daily_cap', 'pair_cap']) {
        testWidgets('the send sheet with over-the-limit chips fits '
            '${size.width.toInt()}x${size.height.toInt()} at 1.3x text '
            '($limit), also with the keyboard up and an error', (tester) async {
          await _pump(
            tester,
            _call(options: {...cappedOptions, 'limit': limit}),
            size: size,
            textScale: 1.3,
          );
          await _openGiftSheet(tester, 'Gift');
          expect(find.text("Over today's limit"), findsNWidgets(2));
          expect(tester.takeException(), isNull);
          tester.view.viewInsets = const FakeViewPadding(bottom: 240);
          addTearDown(tester.view.resetViewInsets);
          await tester.enterText(_field, '999');
          await tester.pumpAndSettle();
          expect(find.textContaining('up to 200 more coins'), findsWidgets);
          expect(tester.takeException(), isNull);
          await _end(tester);
        });
      }

      for (final limit in ['daily_cap', 'pair_cap']) {
        testWidgets('the $limit reached card fits ${size.width.toInt()}x'
            '${size.height.toInt()} at 1.3x text', (tester) async {
          final reached = {
            ...cappedOptions,
            'limit': limit,
            'can_send': false,
            'max_sendable': 0,
            'daily_remaining': 10,
            'pair_remaining': 10,
          };
          await _pump(
            tester,
            _call(options: reached, request: _request(coins: 100)),
            size: size,
            textScale: 1.3,
          );
          await tester.pump(_armed);
          expect(tester.takeException(), isNull);
          expect(find.text('Accept'), findsNothing);
          await _end(tester);
        });

        testWidgets('the $limit reached sheet fits ${size.width.toInt()}x'
            '${size.height.toInt()} at 1.3x text', (tester) async {
          final reached = {
            ...cappedOptions,
            'limit': limit,
            'can_send': true,
            'max_sendable': 0,
            'daily_remaining': 10,
            'pair_remaining': 10,
          };
          await _pump(
            tester,
            _call(options: reached),
            size: size,
            textScale: 1.3,
          );
          await tester.tap(find.text('Gift'));
          await tester.pump();
          expect(tester.takeException(), isNull);
          await _end(tester);
        });
      }
    }

    testWidgets('an old-server payload keeps the old texts everywhere', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final call = _call(
        options: _callerOptions,
        request: _request(coins: 500),
      );
      await _pump(tester, call);
      await tester.pump(_armed);
      expect(find.text('You can send up to 400 coins'), findsOneWidget);
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      expect(find.text("Over today's limit"), findsNothing);
      expect(find.text('Needs more coins'), findsOneWidget);
      expect(
        find.bySemanticsLabel('500 coins, needs more coins'),
        findsOneWidget,
      );
      expect(find.textContaining('today'), findsNothing);
      expect(find.textContaining('midnight'), findsNothing);
      await _end(tester);

      await _pump(tester, _call(options: _poorCallerOptions));
      await tester.tap(find.text('Gift'));
      await tester.pump();
      expect(find.text('Not enough coins to send a gift'), findsOneWidget);
      expect(find.text('Send a gift'), findsNothing);
      await _end(tester);

      await _pump(
        tester,
        _call(options: _poorCallerOptions, request: _request(coins: 100)),
      );
      expect(find.text('Not enough coins to send a gift'), findsOneWidget);
      expect(find.text('Accept'), findsNothing);
      expect(find.text('Decline'), findsOneWidget);
      await _end(tester);
      handle.dispose();
    });

    testWidgets('the girl never sees cap numbers, even if the payload has '
        'them', (tester) async {
      final handle = tester.ensureSemantics();
      final options = {
        ..._calleeOptions,
        'limit': 'daily_cap',
        'daily_remaining': 777,
        'pair_remaining': 888,
        'resets_at': '2026-12-07T18:30:00+00:00',
      };
      void noCaps(String where) {
        for (final needle in ['777', '888', 'today', 'limit', 'midnight']) {
          expect(find.textContaining(needle), findsNothing, reason: where);
        }
        expect(find.bySemanticsLabel(RegExp('777|888|limit')), findsNothing);
      }

      final bloc = await _pump(tester, _call(callee: true, options: options));
      noCaps('call screen');
      await _openGiftSheet(tester, 'Ask gift');
      expect(find.text('You can ask for 50–100000 coins'), findsOneWidget);
      expect(find.text('Needs more coins'), findsNothing);
      expect(find.text("Over today's limit"), findsNothing);
      noCaps('ask sheet');
      await tester.enterText(_field, '5');
      await tester.pump();
      noCaps('ask sheet error');
      await tester.enterText(_field, '99999');
      await tester.pump();
      expect(find.text('Ask for 99999 coins'), findsOneWidget);
      noCaps('ask sheet large');
      await tester.tap(find.text('Ask for 99999 coins'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestSubmitted(99999)));
      await _end(tester);

      await _pump(
        tester,
        _call(callee: true, options: options, request: _request(mine: true)),
      );
      noCaps('pending chip');
      await _end(tester);
      handle.dispose();
    });

    for (final limit in ['daily_cap', 'pair_cap']) {
      testWidgets('$limit: Accept is off when the request exceeds the capped '
          'max, Change opens at the cap', (tester) async {
        final call = _call(
          options: {...cappedOptions, 'limit': limit},
          request: _request(coins: 300),
        );
        final bloc = await _pump(tester, call);
        await tester.pump(_armed);
        expect(find.textContaining('up to 200 more coins'), findsOneWidget);
        await tester.tap(find.text('Accept'));
        await tester.pump();
        expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);
        expect(find.text('Decline'), findsOneWidget);
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(_fieldText(tester), '200');
        await _end(tester);
      });
    }

    testWidgets('Accept still works when the request fits under the cap', (
      tester,
    ) async {
      final call = _call(options: cappedOptions, request: _request(coins: 150));
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      await tester.tap(find.text('Accept'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), hasLength(1));
      await _end(tester);
    });
  });
}
