// The gift UI on the live call screen: buttons, the gift grid sheets, the
// request card and pending chip, toasts, the burst, layout at the compact
// sizes, and the earnings tile.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/gift_catalog_item.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/gift_burst_overlay.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/gift_image.dart';
import 'package:luvzy_app/modules/earnings/domain/entities/earnings_transaction.dart';
import 'package:luvzy_app/modules/earnings/earnings/presentation/widgets/activity_tiles.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/busy_spinner.dart';

import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';

const _callerOptions = {
  'can_send': true,
  'max_sendable': 400,
  'reserve_coins': 100,
};
const _poorCallerOptions = {
  'can_send': false,
  'max_sendable': 0,
  'reserve_coins': 100,
};
const _calleeOptions = {'can_request': true, 'cooldown_until': null};

const _rose = GiftCatalogItem(id: 1, code: 'rose', name: 'Rose', coinPrice: 5);
const _bouquet = GiftCatalogItem(
  id: 2,
  code: 'bouquet',
  name: 'Bouquet',
  coinPrice: 10,
);
const _ring = GiftCatalogItem(
  id: 3,
  code: 'ring',
  name: 'Ring',
  coinPrice: 100,
);
const _crown = GiftCatalogItem(
  id: 4,
  code: 'crown',
  name: 'Crown',
  coinPrice: 500,
);
const _catalog = [_rose, _bouquet, _ring, _crown];

/// A pending request for the Ring (100 coins) unless told otherwise.
Map<String, Object?> _request({
  int id = 7,
  int coins = 100,
  String name = 'Ring',
  int giftId = 3,
  bool mine = false,
}) => giftRequestJson(
  id: id,
  coins: coins,
  name: name,
  giftId: giftId,
  mine: mine,
);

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
  CallGiftInfo? noticeGift,
  int noticeSeq = 0,
  List<GiftCatalogItem> catalog = _catalog,
  CallGiftCatalogStatus catalogStatus = CallGiftCatalogStatus.loaded,
}) => CallGiftPanel(
  request: call.giftRequest,
  options: call.giftOptions,
  summary: call.gifts,
  busy: busy,
  failureMessage: failureMessage,
  failureSeq: failureSeq,
  notice: notice,
  noticeCoins: noticeCoins,
  noticeGift: noticeGift,
  noticeSeq: noticeSeq,
  catalog: catalog,
  catalogStatus: catalogStatus,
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
  CallGiftPanel? panel,
}) async {
  final bloc = await pumpLive(
    tester,
    _state(call, talk: talk, balance: balance, panel: panel),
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

/// Just past the 1.5 s the request card keeps Send off.
const _armed = Duration(milliseconds: 1600);

Finder _tile(String name) => find.byKey(
  ValueKey('gift-tile-${_catalog.firstWhere((g) => g.name == name).id}'),
);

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

    testWidgets('Gift only explains itself when he cannot send', (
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
          label: 'Send a gift, unavailable',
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
    testWidgets('shows every gift with its name and coin price, no amount '
        'field', (tester) async {
      await _pump(tester, _call(options: _callerOptions));
      await _openGiftSheet(tester, 'Gift');

      expect(find.text('Send a gift'), findsOneWidget);
      for (final gift in _catalog) {
        expect(_tile(gift.name), findsOneWidget);
        expect(
          find.descendant(of: _tile(gift.name), matching: find.text(gift.name)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: _tile(gift.name),
            matching: find.text('${gift.coinPrice}'),
          ),
          findsOneWidget,
        );
      }
      // No picture yet: the soft icon circle stands in, once per tile.
      expect(find.byType(GiftFallbackArt), findsNWidgets(_catalog.length));
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Your balance: 560 coins'), findsOneWidget);
      expect(
        find.text('We keep 100 coins on your balance so your call can go on.'),
        findsOneWidget,
      );
      await _end(tester);
    });

    testWidgets('four tiles across on a phone, fewer on a very narrow one', (
      tester,
    ) async {
      await _pump(tester, _call(options: _callerOptions));
      await _openGiftSheet(tester, 'Gift');
      final tops = {
        for (final gift in _catalog)
          gift.name: tester.getTopLeft(_tile(gift.name)).dy,
      };
      expect(tops.values.toSet(), hasLength(1), reason: 'one row of four');
      await _end(tester);

      await _pump(
        tester,
        _call(options: _callerOptions),
        size: const Size(280, 700),
      );
      await _openGiftSheet(tester, 'Gift');
      expect(
        tester.getTopLeft(_tile('Crown')).dy,
        greaterThan(tester.getTopLeft(_tile('Rose')).dy),
        reason: 'three across, the fourth wraps',
      );
      expect(tester.takeException(), isNull);
      await _end(tester);
    });

    testWidgets('a gift above what he can send is off, with the limit shown', (
      tester,
    ) async {
      final bloc = await _pump(tester, _call(options: _callerOptions));
      await _openGiftSheet(tester, 'Gift');

      expect(
        find.text('You can send gifts up to 400 coins right now.'),
        findsOneWidget,
      );
      // Crown (500) is over the 400 limit: tapping it selects nothing.
      await tester.tap(_tile('Crown'));
      await tester.pump();
      expect(find.text('Send gift'), findsOneWidget);
      expect(find.text('Send Crown · 500 coins'), findsNothing);
      expect(bloc.events.whereType<CallGiftSendRequested>(), isEmpty);

      await tester.tap(_tile('Ring'));
      await tester.pump();
      expect(find.text('Send Ring · 100 coins'), findsOneWidget);
      // 600 s of talk, 100 coins = 3 whole minutes at 40/min.
      expect(find.text('Call time after gift: about 7 min'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('two steps: select a tile, then send it', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');

      await tester.tap(_tile('Bouquet'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftSendRequested>(), isEmpty);
      expect(find.text('Send Bouquet · 10 coins'), findsOneWidget);

      await tester.tap(find.text('Send Bouquet · 10 coins'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftSendRequested(_bouquet)));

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
            noticeCoins: 10,
            noticeGift: const CallGiftInfo(
              giftId: 2,
              name: 'Bouquet',
              coins: 10,
            ),
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      expect(find.text('You sent a Bouquet'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a sent notice without a gift keeps the coins wording', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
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
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift sent: 120 coins'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a failure shows inline, keeps the sheet and the pick, and a '
        'new pick clears it', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.tap(_tile('Ring'));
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
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text('Send a gift'), findsOneWidget);
      expect(find.text('Send Ring · 100 coins'), findsOneWidget);

      await tester.tap(_tile('Bouquet'));
      await tester.pump();
      expect(find.text('Too much.'), findsNothing);

      bloc.show(_state(call, panel: _panel(call, failureSeq: 2)));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('The gift could not be completed. Please try again.'),
        findsOneWidget,
      );
      await _end(tester);
    });

    testWidgets('a price change reloaded under the sheet updates the button, '
        'and a gift now too dear drops the pick', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.tap(_tile('Ring'));
      await tester.pump();
      expect(find.text('Send Ring · 100 coins'), findsOneWidget);

      const dearer = GiftCatalogItem(
        id: 3,
        code: 'ring',
        name: 'Ring',
        coinPrice: 150,
      );
      bloc.show(
        _state(
          call,
          panel: _panel(call, catalog: const [_rose, _bouquet, dearer, _crown]),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Send Ring · 150 coins'), findsOneWidget);

      const gone = GiftCatalogItem(
        id: 3,
        code: 'ring',
        name: 'Ring',
        coinPrice: 450,
      );
      bloc.show(
        _state(
          call,
          panel: _panel(call, catalog: const [_rose, _bouquet, gone, _crown]),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Send gift'), findsOneWidget);
      expect(find.text('Send Ring · 450 coins'), findsNothing);
      await _end(tester);
    });

    testWidgets('loading shows a spinner and asks for the catalog when it '
        'never started', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(
        tester,
        call,
        panel: _panel(
          call,
          catalog: const [],
          catalogStatus: CallGiftCatalogStatus.idle,
        ),
      );
      await tester.tap(find.text('Gift'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('gift-catalog-loading')),
        findsOneWidget,
      );
      expect(find.text('Send gift'), findsOneWidget);
      expect(bloc.events, contains(const ActiveCallGiftCatalogRequested()));

      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            catalog: const [],
            catalogStatus: CallGiftCatalogStatus.loading,
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('gift-catalog-loading')),
        findsOneWidget,
      );

      bloc.show(_state(call));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('gift-catalog-loading')), findsNothing);
      expect(_tile('Rose'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a failed load says so and Try again asks once more', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(
        tester,
        call,
        panel: _panel(
          call,
          catalog: const [],
          catalogStatus: CallGiftCatalogStatus.failed,
        ),
      );
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('The gifts could not be loaded.'), findsOneWidget);
      expect(bloc.events.whereType<ActiveCallGiftCatalogRequested>(), isEmpty);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(
        bloc.events.whereType<ActiveCallGiftCatalogRequested>(),
        hasLength(1),
      );
      await _end(tester);
    });

    testWidgets('an empty catalog says so', (tester) async {
      final call = _call(options: _callerOptions);
      await _pump(tester, call, panel: _panel(call, catalog: const []));
      await _openGiftSheet(tester, 'Gift');
      expect(find.text('No gifts are available right now.'), findsOneWidget);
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
      'max_sendable': remaining < 5 ? 0 : remaining,
      'limit': ?limit,
      'daily_remaining': remaining,
      'pair_remaining': remaining,
      'resets_at': '2026-12-07T18:30:00+00:00',
    };

    for (final c in [
      (
        'daily_cap',
        'You can send up to 150 more coins today.',
        'Daily gift limit reached. Resets at ${_resetClock()}.',
      ),
      (
        'pair_cap',
        'You can send up to 150 more coins to this person today.',
        "Today's gift limit for this person is reached. "
            'Resets at ${_resetClock()}.',
      ),
    ]) {
      testWidgets('${c.$1}: the sheet shows the cap left and turns off gifts '
          'above it', (tester) async {
        final call = _call(options: capped(c.$1, remaining: 150));
        await _pump(tester, call);
        await _openGiftSheet(tester, 'Gift');
        expect(find.text(c.$2), findsOneWidget);
        await tester.tap(_tile('Crown'));
        await tester.pump();
        expect(find.text('Send Crown · 500 coins'), findsNothing);
        await tester.tap(_tile('Ring'));
        await tester.pump();
        expect(find.text('Send Ring · 100 coins'), findsOneWidget);
        await _end(tester);
      });

      testWidgets('${c.$1}: cap reached turns every tile off with the '
          'reason', (tester) async {
        final call = _call(options: capped(c.$1, remaining: 0, canSend: false));
        // The sheet is open while sending is on; then the cap is reached.
        final bloc = await _pump(
          tester,
          _call(options: capped(null, remaining: 400)),
        );
        await _openGiftSheet(tester, 'Gift');
        bloc.show(_state(call));
        await tester.pump();
        await tester.pump();
        expect(find.text(c.$3), findsWidgets);
        await tester.tap(_tile('Rose'));
        await tester.pump();
        expect(find.text('Send Rose · 5 coins'), findsNothing);
        expect(find.text('Send gift'), findsOneWidget);
        await _end(tester);
      });

      testWidgets('${c.$1}: cap reached leaves Decline only on the card', (
        tester,
      ) async {
        final call = _call(
          options: capped(c.$1, remaining: 0, canSend: false),
          request: _request(),
        );
        await _pump(tester, call);
        await tester.pump(_armed);
        expect(find.text(c.$3), findsOneWidget);
        expect(find.text('Send'), findsNothing);
        expect(find.text('Decline'), findsOneWidget);
        await _end(tester);
      });
    }

    testWidgets('the card offers Send for an affordable request even when '
        'no listed gift is affordable', (tester) async {
      // She asked for a 5-coin gift; the cheapest gift now costs more, so
      // can_send is false, but this request's frozen price still fits.
      final call = _call(
        options: {..._callerOptions, 'can_send': false, 'max_sendable': 7},
        request: _request(coins: 5, name: 'Rose', giftId: 1),
      );
      await _pump(tester, call);
      await tester.pump(_armed);
      expect(find.text('Send'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the reset time follows the 24-hour setting; no time reads '
        'midnight (IST)', (tester) async {
      tester.platformDispatcher.alwaysUse24HourFormatTestValue = true;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final call = _call(
        options: capped('daily_cap', remaining: 0, canSend: false),
        request: _request(),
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
          request: _request(),
        ),
      );
      expect(find.text(_pairMidnight), findsOneWidget);
      await _end(tester);
    });

    testWidgets('paused reads the same on the toast and the card', (
      tester,
    ) async {
      const paused = 'Gifts are not available right now';
      final pausedOptions = {..._poorCallerOptions, 'limit': 'paused'};

      await _pump(tester, _call(options: pausedOptions));
      await tester.tap(find.text('Gift'));
      await tester.pump();
      expect(find.text(paused), findsOneWidget, reason: 'toast');
      await _end(tester);

      await _pump(tester, _call(options: pausedOptions, request: _request()));
      expect(find.text(paused), findsOneWidget, reason: 'card');
      await _end(tester);
    });
  });

  group('incoming request card', () {
    testWidgets('shows the gift and offers only Send and Decline', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      expect(find.text('Ananya asked for a Ring'), findsOneWidget);
      expect(find.text('100 coins'), findsOneWidget);
      expect(find.textContaining('Expires in'), findsOneWidget);
      expect(find.byType(GiftImage), findsWidgets);
      await tester.pump(_armed);

      // No way to change what was asked.
      expect(find.text('Change'), findsNothing);
      expect(find.text('Accept'), findsNothing);
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestAccepted(7)));

      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestDeclined(7)));
      await _end(tester);
    });

    testWidgets('a request above his limit: Send off with a hint', (
      tester,
    ) async {
      final call = _call(
        options: _callerOptions,
        request: _request(coins: 500, name: 'Crown', giftId: 4),
      );
      final bloc = await _pump(tester, call);
      await tester.pump(_armed);
      expect(find.text('You can send up to 400 coins'), findsOneWidget);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);
      expect(find.text('Decline'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('Send wakes up after 1.5 s; Decline is ready at once', (
      tester,
    ) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);

      await tester.tap(find.text('Send'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);

      await tester.pump(const Duration(milliseconds: 1300));
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>(),
        isEmpty,
        reason: 'still inside the 1.5 s window',
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>().single,
        const CallGiftRequestAccepted(7),
      );
      await _end(tester);

      final fresh = await _pump(tester, call);
      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(fresh.events, contains(const CallGiftRequestDeclined(7)));
      await _end(tester);
    });

    testWidgets('a new request id re-arms the delay and shows the new gift', (
      tester,
    ) async {
      final first = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, first);
      await tester.pump(_armed);

      // She swaps the request for another gift; the card changes under him.
      final swapped = _call(
        options: _callerOptions,
        request: _request(id: 8, coins: 10, name: 'Bouquet', giftId: 2),
      );
      bloc.show(_state(swapped));
      await tester.pump();
      await tester.pump();
      expect(find.text('Ananya asked for a Bouquet'), findsOneWidget);
      expect(find.text('10 coins'), findsOneWidget);

      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(bloc.events.whereType<CallGiftRequestAccepted>(), isEmpty);

      await tester.pump(_armed);
      await tester.tap(find.text('Send'));
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftRequestAccepted>().single,
        const CallGiftRequestAccepted(8),
      );
      await _end(tester);
    });

    testWidgets('the waiting button says so to screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _call(options: _callerOptions, request: _request()));
      expect(
        tester.getSemantics(find.text('Send')).hint,
        contains('Available in a moment'),
      );
      await tester.pump(_armed);
      expect(
        tester.getSemantics(find.text('Send')).hint,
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
      expect(find.text('Send'), findsNothing);
      await tester.tap(find.text('Decline'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestDeclined(7)));
      await _end(tester);
    });

    testWidgets('the card announces itself once and has no per-second live '
        'region', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _call(options: _callerOptions, request: _request()));
      final title = tester.getSemantics(find.text('Ananya asked for a Ring'));
      // The title is a live region; the countdown line is not exposed.
      expect(
        title.getSemanticsData().hasFlag(SemanticsFlag.isLiveRegion),
        isTrue,
      );
      expect(find.bySemanticsLabel(RegExp('Expires in')), findsNothing);
      handle.dispose();
      await _end(tester);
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

  group('callee', () {
    testWidgets('request sheet: never limited by balance, Ask for the gift, '
        'then the pending chip with Cancel', (tester) async {
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');

      expect(find.text('Ask for a gift'), findsWidgets);
      expect(find.textContaining('balance:'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Ask for a gift'), findsWidgets);
      // Even the dearest gift can be asked for.
      await tester.tap(_tile('Crown'));
      await tester.pump();
      expect(find.text('Ask for Crown'), findsOneWidget);
      await tester.tap(find.text('Ask for Crown'));
      await tester.pump();
      expect(bloc.events, contains(const CallGiftRequestSubmitted(_crown)));

      final pending = _call(
        callee: true,
        options: _calleeOptions,
        request: _request(mine: true, coins: 500, name: 'Crown', giftId: 4),
      );
      bloc.show(
        _state(pending, panel: _panel(pending, busy: CallGiftBusy.requesting)),
      );
      await tester.pump();
      bloc.show(_state(pending));
      await tester.pumpAndSettle();
      expect(find.text('Ask for a gift'), findsNothing);
      expect(find.text('Waiting for Ananya… Crown'), findsOneWidget);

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
      // The tiles are off while asking is closed.
      await tester.tap(_tile('Rose'));
      await tester.pump();
      expect(find.text('Ask for Rose'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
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
      await tester.tap(_tile('Rose'));
      await tester.pump();
      expect(find.text('Ask for Rose'), findsOneWidget);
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
            noticeCoins: 100,
            noticeGift: const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Ananya sent you a Ring. Earned ₹52.00 so far'),
        findsOneWidget,
      );

      // An older gift row has no name: the coins wording stays.
      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.received,
            noticeCoins: 300,
            noticeSeq: 2,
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
            noticeCoins: 100,
            noticeSeq: 3,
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
            noticeCoins: 100,
            noticeSeq: 4,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Your request expired'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.requested, noticeSeq: 5),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request sent.'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.cancelled, noticeSeq: 6),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request cancelled.'), findsOneWidget);

      bloc.show(
        _state(
          call,
          panel: _panel(call, notice: CallGiftNotice.youDeclined, noticeSeq: 7),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Gift request declined.'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the caller is told when she asks for a gift', (tester) async {
      final call = _call(options: _callerOptions, request: _request());
      final bloc = await _pump(tester, call);
      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.incomingRequest,
            noticeCoins: 100,
            noticeGift: const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.text('Ananya asks for a Ring'), findsOneWidget);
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

      await _pump(tester, _call(callee: true, options: options));
      noCaps('call screen');
      await _openGiftSheet(tester, 'Ask gift');
      noCaps('ask sheet');
      await _end(tester);

      await _pump(
        tester,
        _call(callee: true, options: options, request: _request(mine: true)),
      );
      noCaps('pending chip');
      await _end(tester);
      handle.dispose();
    });
  });

  group('gift image and burst', () {
    testWidgets('a gift without a picture shows the icon circle', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: GiftImage(imageUrl: null, size: 60)),
        ),
      );
      expect(find.byType(GiftFallbackArt), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.card_giftcard), findsOneWidget);
    });

    testWidgets('a picture is a plain network image decoded to its square', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GiftImage(
              imageUrl: 'https://cdn.luvzy.test/gifts/3/ring.png',
              size: 64,
            ),
          ),
        ),
      );
      final image = tester.widget<Image>(find.byType(Image));
      final provider = image.image;
      expect(provider, isA<ResizeImage>());
      final resize = provider as ResizeImage;
      expect(resize.policy, ResizeImagePolicy.fit);
      final side = (64 * tester.view.devicePixelRatio).round();
      expect(resize.width, side);
      expect(resize.height, side);
      final network = resize.imageProvider as NetworkImage;
      expect(network.url, 'https://cdn.luvzy.test/gifts/3/ring.png');
      expect(network.headers, isNull, reason: 'no auth headers');
      // Until it arrives (or when it fails) the icon circle stays.
      expect(find.byType(GiftFallbackArt), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the burst plays once per new seq and then goes away', (
      tester,
    ) async {
      Widget host(int seq) => MaterialApp(
        home: Scaffold(
          body: Center(
            child: GiftBurstOverlay(
              seq: seq,
              gift: const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(0));
      expect(find.byType(GiftFallbackArt), findsNothing);

      await tester.pumpWidget(host(1));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(GiftFallbackArt), findsOneWidget);
      await tester.pump(GiftBurstOverlay.duration);
      await tester.pump();
      expect(find.byType(GiftFallbackArt), findsNothing);

      await tester.pumpWidget(host(2));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(GiftFallbackArt), findsOneWidget);
      await tester.pump(GiftBurstOverlay.duration);
    });

    testWidgets('with reduced motion the burst only fades, without scaling', (
      tester,
    ) async {
      Widget host(int seq) => MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: GiftBurstOverlay(
                seq: seq,
                gift: const CallGiftInfo(name: 'Rose', coins: 5),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(host(0));
      await tester.pumpWidget(host(1));
      await tester.pump(const Duration(milliseconds: 50));
      final scale = tester.widget<Transform>(
        find.descendant(
          of: find.byType(GiftBurstOverlay),
          matching: find.byType(Transform),
        ),
      );
      expect(scale.transform.getMaxScaleOnAxis(), 1.0);
      await tester.pump(GiftBurstOverlay.duration);
    });

    testWidgets('the call screen pops the gift when one is sent', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      expect(
        find.descendant(
          of: find.byType(GiftBurstOverlay),
          matching: find.byType(GiftFallbackArt),
        ),
        findsNothing,
      );
      bloc.show(
        _state(
          call,
          panel: _panel(
            call,
            notice: CallGiftNotice.sent,
            noticeCoins: 100,
            noticeGift: const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        find.descendant(
          of: find.byType(GiftBurstOverlay),
          matching: find.byType(GiftFallbackArt),
        ),
        findsOneWidget,
      );
      await tester.pump(GiftBurstOverlay.duration);
      await _end(tester);
    });
  });

  group('with a sheet open', () {
    testWidgets('a lost answer: failure inline, then the refresh says the '
        'gift landed and the sheet closes', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.tap(_tile('Ring'));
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
            noticeGift: const CallGiftInfo(giftId: 3, name: 'Ring', coins: 100),
            noticeSeq: 1,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('You sent a Ring'), findsOneWidget);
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

    testWidgets('a send sheet: success twice within 200 ms closes it once and '
        'never reaches the call screen', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.tap(_tile('Ring'));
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
      expect(bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the call ends under a sheet: Ended, then Idle', (
      tester,
    ) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');

      bloc.show(ActiveCallEnded(call: call));
      await tester.pump(const Duration(milliseconds: 50));
      bloc.show(const ActiveCallIdle());
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.text('Send a gift'), findsNothing);
      expect(bloc.events.whereType<ActiveCallHangUpRequested>(), isEmpty);
      expect(bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the callee request sheet closes when gift_options becomes '
        'null mid-call', (tester) async {
      final call = _call(callee: true, options: _calleeOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Ask gift');
      expect(find.text('Ask for a gift'), findsWidgets);

      bloc.show(_state(_call(callee: true)));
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

    testWidgets('while sending, tapping a tile or the busy button sends '
        'nothing more', (tester) async {
      final call = _call(options: _callerOptions);
      final bloc = await _pump(tester, call);
      await _openGiftSheet(tester, 'Gift');
      await tester.tap(_tile('Ring'));
      await tester.pump();

      bloc.show(_state(call, panel: _panel(call, busy: CallGiftBusy.sending)));
      await tester.pump();
      final before = bloc.events.whereType<CallGiftSendRequested>().length;
      await tester.tap(_tile('Bouquet'));
      await tester.tap(find.byType(BusySpinner), warnIfMissed: false);
      await tester.pump();
      expect(
        bloc.events.whereType<CallGiftSendRequested>().length,
        before,
        reason: 'a busy sheet sends nothing',
      );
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

    // A long catalog with long names, as the seeded one is.
    const longCatalog = [
      GiftCatalogItem(id: 1, code: 'rose', name: 'Rose', coinPrice: 5),
      GiftCatalogItem(id: 2, code: 'bouquet', name: 'Bouquet', coinPrice: 10),
      GiftCatalogItem(id: 3, code: 'heart', name: 'Heart', coinPrice: 15),
      GiftCatalogItem(
        id: 4,
        code: 'jewel-box',
        name: 'Jewel box',
        coinPrice: 20,
      ),
      GiftCatalogItem(id: 5, code: 'kiss', name: 'Kiss', coinPrice: 25),
      GiftCatalogItem(id: 6, code: 'perfume', name: 'Perfume', coinPrice: 30),
      GiftCatalogItem(
        id: 7,
        code: 'glass-box',
        name: 'Glass box',
        coinPrice: 40,
      ),
      GiftCatalogItem(
        id: 8,
        code: 'chocolate-box',
        name: 'Chocolate box',
        coinPrice: 50,
      ),
      GiftCatalogItem(
        id: 9,
        code: 'teddy-bear',
        name: 'Teddy bear',
        coinPrice: 70,
      ),
      GiftCatalogItem(id: 10, code: 'crown', name: 'Crown', coinPrice: 500000),
    ];

    for (final size in sizes) {
      testWidgets('the send and ask sheets fit ${size.width.toInt()}x'
          '${size.height.toInt()} at 1.3x text with a long catalog and an error '
          'showing', (tester) async {
        final call = _call(options: _callerOptions);
        final bloc = await _pump(
          tester,
          call,
          size: size,
          textScale: 1.3,
          panel: _panel(call, catalog: longCatalog),
        );
        await _openGiftSheet(tester, 'Gift');
        await tester.tap(find.byKey(const ValueKey('gift-tile-8')));
        await tester.pump();
        bloc.show(
          _state(
            call,
            panel: _panel(
              call,
              catalog: longCatalog,
              failureMessage: 'A long message from the server that wraps.',
              failureSeq: 1,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _end(tester);

        final callee = _call(callee: true, options: _calleeOptions);
        await _pump(
          tester,
          callee,
          size: size,
          textScale: 1.3,
          panel: _panel(callee, catalog: longCatalog),
        );
        await _openGiftSheet(tester, 'Ask gift');
        expect(tester.takeException(), isNull);
        await _end(tester);
      });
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

  group('lifecycle on the screen', () {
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
      expect(find.text('Send'), findsNothing);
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
  });
}
