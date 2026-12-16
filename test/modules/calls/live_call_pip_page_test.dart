// The live call screen as a Picture-in-Picture window: what it shows, what it
// holds back (toasts, closing) until it is expanded, when the minimize button
// shows and when leaving the app may turn the call into a floating window.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:luvzy_app/core/navigation/app_routes.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/gift_catalog_item.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_messages.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/app_toast.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../helpers/pump_app.dart';

/// A remote view with state, handed out as one cached instance the way the
/// real gateway does: mounting it twice would black one of the two out.
class _ProbeView extends StatefulWidget {
  const _ProbeView({super.key});

  static int inits = 0;
  static int disposes = 0;

  @override
  State<_ProbeView> createState() => _ProbeViewState();
}

class _ProbeViewState extends State<_ProbeView> {
  @override
  void initState() {
    super.initState();
    _ProbeView.inits++;
  }

  @override
  void dispose() {
    _ProbeView.disposes++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const ColoredBox(color: Colors.teal);
}

class _TrackingRtc extends FakeRtc {
  final _view = const _ProbeView(key: ValueKey('remote-view'));

  Widget get probe => _view;

  @override
  Widget remoteView({required int uid, required String channel}) => _view;
}

class _Page {
  _Page(this.bloc, this.router, this.h, this.rtc);

  final ScriptedActiveCallBloc bloc;
  final GoRouter router;
  final CallHarness h;
  final _TrackingRtc rtc;

  FakeCallPictureInPicture get pip => h.pip;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump(tick);
  await tester.pump(tick);
}

/// The live call route over a scripted [state], with a PiP bloc that read its
/// status (the device can minimize unless [canMinimize] is false).
Future<_Page> _pump(
  WidgetTester tester,
  ActiveCallState state, {
  bool canMinimize = true,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final rtc = _TrackingRtc();
  final h = CallHarness(rtcEngine: rtc);
  h.pip.statusValue = CallPipStatus(
    available: canMinimize,
    pipSupported: canMinimize,
    inPip: false,
  );
  h.api
    ..reply(
      'GET',
      '/calls/5',
      200,
      callBody(
        callJson(
          status: 'ended',
          direction: 'outgoing',
          duration: 140,
          answered: true,
        ),
      ),
    )
    ..reply('POST', '/calls/5/end', 200, callBody(callJson(status: 'ended')));
  final bloc = ScriptedActiveCallBloc(h, state);
  final summary = callSummaryBlocFor(h.repository);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(path: '/home', builder: (_, _) => const Text('home')),
      GoRoute(
        path: AppRoutes.liveCall,
        builder: (_, _) => BlocProvider<CallSummaryBloc>.value(
          value: summary,
          child: const LiveCallPage(),
        ),
      ),
      GoRoute(path: AppRoutes.wallet, builder: (_, _) => const Text('wallet')),
    ],
  );
  addTearDown(() {
    router.dispose();
    bloc.close();
    summary.close();
    h.dispose();
  });
  h.pipBloc.add(const CallPipStarted());
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ActiveCallBloc>.value(value: bloc),
          BlocProvider<CallPipBloc>.value(value: h.pipBloc),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        ),
      ),
    ),
  );
  await _settle(tester);
  unawaited(router.push(AppRoutes.liveCall));
  await _flush(tester);
  return _Page(bloc, router, h, rtc);
}

Future<void> _enterPip(WidgetTester tester, _Page page) async {
  page.pip.emitChange(inPip: true);
  await _settle(tester);
}

Future<void> _leavePip(
  WidgetTester tester,
  _Page page, {
  bool dismissed = false,
}) async {
  page.pip.emitChange(inPip: false, dismissed: dismissed);
  await _settle(tester);
  await tester.pump(const Duration(milliseconds: 400));
}

/// Unmounts the screen and lets toasts go.
Future<void> _end(WidgetTester tester) async {
  AppToast.dismiss();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

ActiveCallOngoing _ongoing({
  String type = 'video',
  bool muted = false,
  int elapsed = 7,
  bool remoteCameraOff = false,
  bool reconnecting = false,
  int? remoteUid = 12,
  int? talk,
  CallTimeWarning timeWarning = CallTimeWarning.none,
  int timeWarningAlert = 0,
  bool lowBalance = false,
  CallGiftPanel? gift,
  CallRecord? call,
}) => ActiveCallOngoing(
  call: call ?? scriptedCall(type: type),
  rtc: scriptedRtc,
  balance: 560,
  muted: muted,
  remoteUid: remoteUid,
  remoteCameraOff: remoteCameraOff,
  reconnecting: reconnecting,
  elapsedSeconds: elapsed,
  speakerOn: type == 'video',
  talkSecondsRemaining: talk,
  timeWarning: timeWarning,
  timeWarningAlert: timeWarningAlert,
  lowBalance: lowBalance,
  gift: gift ?? const CallGiftPanel(),
);

final _remote = find.byKey(const ValueKey('remote-view'));
const _alertText = '2 minutes of call time left. Buy coins to keep talking.';

void main() {
  setUp(() {
    _ProbeView.inits = 0;
    _ProbeView.disposes = 0;
  });

  group('video Picture-in-Picture', () {
    testWidgets('shows only the remote view, full-bleed', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(find.byTooltip('End call'), findsOneWidget);
      expect(find.byKey(const ValueKey('local-view')), findsOneWidget);

      await _enterPip(tester, page);
      expect(_remote, findsOneWidget);
      expect(tester.getSize(_remote), const Size(390, 844));
      expect(find.byKey(const ValueKey('local-view')), findsNothing);
      expect(find.byKey(const ValueKey('local-preview')), findsNothing);
      expect(find.byTooltip('End call'), findsNothing);
      expect(find.byTooltip('Minimize call'), findsNothing);
      expect(find.text('Mic'), findsNothing);
      expect(find.text('Camera'), findsNothing);
      expect(find.text('Flip'), findsNothing);
      expect(find.text('Ananya · Video call'), findsNothing);
      expect(find.text('LIVE'), findsNothing);
      expect(find.byKey(const ValueKey('call-pip-status')), findsNothing);
      await _end(tester);
    });

    testWidgets('keeps the same remote view mounted at Stack index 0 across '
        'the PiP toggle', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(_ProbeView.inits, 1);
      expect(_ProbeView.disposes, 0);

      Stack stackOf() => tester.widget<Stack>(
        find.ancestor(of: _remote, matching: find.byType(Stack)).first,
      );
      expect(identical(stackOf().children.first, page.rtc.probe), isTrue);
      final element = tester.element(_remote);

      await _enterPip(tester, page);
      expect(_remote, findsOneWidget);
      expect(identical(stackOf().children.first, page.rtc.probe), isTrue);
      expect(tester.element(_remote), same(element));
      expect(_ProbeView.inits, 1, reason: 'no second remote view mounted');
      expect(_ProbeView.disposes, 0, reason: 'the remote view was not rebuilt');

      await _leavePip(tester, page);
      expect(_remote, findsOneWidget);
      expect(identical(stackOf().children.first, page.rtc.probe), isTrue);
      expect(tester.element(_remote), same(element));
      expect(_ProbeView.inits, 1);
      expect(_ProbeView.disposes, 0);
      expect(find.byTooltip('End call'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a balance warning shows a pill over the video', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      expect(find.byKey(const ValueKey('call-pip-warning')), findsNothing);

      page.bloc.show(_ongoing(lowBalance: true));
      await _settle(tester);
      expect(_remote, findsOneWidget);
      expect(find.byKey(const ValueKey('call-pip-warning')), findsOneWidget);
      expect(find.text('Low balance'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a peer with the camera off gets the card, not the video', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      page.bloc.show(_ongoing(remoteCameraOff: true, elapsed: 75));
      await _settle(tester);
      expect(_remote, findsNothing);
      expect(find.text('Ananya'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        '01:15',
      );
      await _end(tester);
    });

    testWidgets('reconnecting says so on the card', (tester) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      page.bloc.show(_ongoing(reconnecting: true));
      await _settle(tester);
      expect(_remote, findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        appText.callsScreenStatusReconnecting,
      );
      await _end(tester);
    });

    testWidgets('a video call without a remote uid yet says Connecting', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing(remoteUid: null));
      await _enterPip(tester, page);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        appText.callsScreenStatusConnecting,
      );
      await _end(tester);
    });
  });

  group('audio and ringing Picture-in-Picture', () {
    testWidgets('an audio call shows name, mm:ss timer and no mute icon', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing(type: 'audio', elapsed: 65));
      expect(find.byKey(const ValueKey('call-pip-status')), findsNothing);
      await _enterPip(tester, page);
      expect(find.text('Ananya'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        '01:05',
      );
      expect(find.byKey(const ValueKey('call-pip-muted')), findsNothing);
      expect(find.byTooltip('End call'), findsNothing);
      expect(find.text('Mic'), findsNothing);
      await _end(tester);
    });

    testWidgets('the mute icon follows the microphone', (tester) async {
      final page = await _pump(
        tester,
        _ongoing(type: 'audio', muted: true, elapsed: 5),
      );
      await _enterPip(tester, page);
      expect(find.byKey(const ValueKey('call-pip-muted')), findsOneWidget);
      expect(find.text('00:05'), findsOneWidget);

      page.bloc.show(_ongoing(type: 'audio', elapsed: 6));
      await _settle(tester);
      expect(find.byKey(const ValueKey('call-pip-muted')), findsNothing);
      expect(find.text('00:06'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('the timer follows the clock', (tester) async {
      final page = await _pump(tester, _ongoing(type: 'audio', elapsed: 59));
      await _enterPip(tester, page);
      expect(find.text('00:59'), findsOneWidget);
      page.bloc.show(_ongoing(type: 'audio', elapsed: 60));
      await _settle(tester);
      expect(find.text('01:00'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a ringing call says Ringing', (tester) async {
      final page = await _pump(tester, scriptedState(ringing: true));
      await _enterPip(tester, page);
      expect(_remote, findsNothing, reason: 'no video while ringing');
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        appText.callsPipRinging,
      );
      expect(find.text('Ananya'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('an incoming call still connecting says Connecting', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        scriptedState(ringing: true, direction: 'incoming'),
      );
      await _enterPip(tester, page);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        appText.callsScreenStatusConnecting,
      );
      await _end(tester);
    });

    testWidgets('an ending call shows the Call ended card', (tester) async {
      final page = await _pump(tester, _ongoing(type: 'audio'));
      await _enterPip(tester, page);
      page.bloc.show(
        ActiveCallEnding(
          call: scriptedCall(type: 'audio'),
          rtc: scriptedRtc,
          elapsedSeconds: 125,
        ),
      );
      await _settle(tester);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        'Call ended · 02:05',
      );
      await _end(tester);
    });
  });

  group('toasts in Picture-in-Picture', () {
    testWidgets('a time warning toasts when expanded', (tester) async {
      final page = await _pump(tester, _ongoing());
      page.bloc.show(
        _ongoing(
          talk: 120,
          timeWarning: CallTimeWarning.twoMinutes,
          timeWarningAlert: 1,
        ),
      );
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_alertText), findsOneWidget);
      await _end(tester);
    });

    testWidgets('no toast while the window is a Picture-in-Picture window', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      page.bloc.show(
        _ongoing(
          talk: 120,
          timeWarning: CallTimeWarning.twoMinutes,
          timeWarningAlert: 1,
        ),
      );
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(_alertText), findsNothing);
      await _end(tester);
    });

    testWidgets('no control-failure toast in Picture-in-Picture either', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      page.bloc.show(
        ActiveCallOngoing(
          call: scriptedCall(),
          rtc: scriptedRtc,
          remoteUid: 12,
          controlIssue: CallControlIssue.microphone,
          controlSeq: 1,
        ),
      );
      await _settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(appText.callsLiveControlMicFailed), findsNothing);
      await _end(tester);
    });
  });

  group('a call that ends in Picture-in-Picture', () {
    testWidgets('an answered call shows the ended card, then the summary once '
        'expanded', (tester) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      final answered = callRecord(
        callJson(
          status: 'ended',
          answered: true,
          duration: 140,
          endReason: 'hangup',
        ),
      );
      page.bloc.show(ActiveCallEnded(call: answered));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('call-pip-status'))).data,
        'Call ended · 02:20',
      );
      expect(find.text('Ananya'), findsOneWidget);
      expect(find.text('Talk time'), findsNothing);
      expect(find.byKey(const ValueKey('call-summary-done')), findsNothing);

      await _leavePip(tester, page);
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.byKey(const ValueKey('call-pip-status')), findsNothing);
      expect(find.text('Talk time'), findsOneWidget);
      expect(find.byKey(const ValueKey('call-summary-done')), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a never-connected end does not close or toast until '
        'expanded', (tester) async {
      final page = await _pump(tester, scriptedState(ringing: true));
      await _enterPip(tester, page);
      page.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await _flush(tester);
      final message = appText.callEndMessage(CallEndReason.noAnswer, null)!;
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.text('home'), findsNothing);
      expect(find.text(message), findsNothing);

      await _leavePip(tester, page);
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(find.text(message), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a deferred end never closes a call that started meanwhile', (
      tester,
    ) async {
      final page = await _pump(tester, scriptedState(ringing: true));
      await _enterPip(tester, page);
      page.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);

      // A new call becomes active before the window is expanded.
      page.bloc.show(scriptedState(ringing: true));
      await _flush(tester);
      await _leavePip(tester, page);
      await _flush(tester);

      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.text('home'), findsNothing);
      expect(page.bloc.hangUps, 0, reason: 'the new call is not hung up');
      expect(
        find.text(appText.callEndMessage(CallEndReason.noAnswer, null)!),
        findsNothing,
      );
      await _end(tester);
    });

    testWidgets('a never-connected end when expanded closes and toasts at '
        'once', (tester) async {
      final page = await _pump(tester, scriptedState(ringing: true));
      page.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await _flush(tester);
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(
        find.text(appText.callEndMessage(CallEndReason.noAnswer, null)!),
        findsOneWidget,
      );
      await _end(tester);
    });
  });

  group('minimize button', () {
    testWidgets('shows on a running call when the device can minimize', (
      tester,
    ) async {
      await _pump(tester, _ongoing());
      expect(find.byTooltip('Minimize call'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('shows on an outgoing call that is still ringing', (
      tester,
    ) async {
      await _pump(tester, scriptedState(ringing: true));
      expect(find.byTooltip('Minimize call'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('is absent when the device cannot minimize', (tester) async {
      await _pump(tester, _ongoing(), canMinimize: false);
      expect(find.byTooltip('Minimize call'), findsNothing);
      await _end(tester);
    });

    testWidgets('is absent while ending', (tester) async {
      await _pump(
        tester,
        ActiveCallEnding(call: scriptedCall(), rtc: scriptedRtc),
      );
      expect(find.byTooltip('Minimize call'), findsNothing);
      await _end(tester);
    });

    testWidgets('is absent in Picture-in-Picture and returns on expand', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      await _enterPip(tester, page);
      expect(find.byTooltip('Minimize call'), findsNothing);
      await _leavePip(tester, page);
      expect(find.byTooltip('Minimize call'), findsOneWidget);
      await _end(tester);
    });

    testWidgets('a tap asks the platform and leaves the screen as it is', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing());
      for (final result in CallMinimizeResult.values) {
        page.pip.minimizeResult = result;
        await tester.tap(find.byTooltip('Minimize call'));
        await tester.pump(tick);
        await tester.pump(tick);
      }
      expect(page.pip.minimizes, CallMinimizeResult.values.length);
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.byTooltip('Minimize call'), findsOneWidget);
      expect(find.byTooltip('End call'), findsOneWidget);
      expect(page.bloc.hangUps, 0);
      await _end(tester);
    });
  });

  group('system back', () {
    testWidgets('minimizes the call instead of hanging up', (tester) async {
      final page = await _pump(tester, _ongoing());
      await tester.binding.handlePopRoute();
      await tester.pump(tick);
      await tester.pump(tick);
      expect(page.pip.minimizes, 1);
      expect(page.bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });

    testWidgets('asks before ending when the device cannot minimize', (
      tester,
    ) async {
      final page = await _pump(tester, _ongoing(), canMinimize: false);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsOneWidget);
      expect(page.bloc.hangUps, 0);
      expect(page.pip.minimizes, 0);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsNothing);
      expect(page.bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('End call'),
        ),
      );
      await tester.pump(tick);
      expect(page.bloc.hangUps, 1);
      await _end(tester);
    });

    testWidgets('Back on the dialog closes only the dialog', (tester) async {
      final page = await _pump(tester, _ongoing(), canMinimize: false);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsNothing);
      expect(page.bloc.hangUps, 0);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await _end(tester);
    });

    Future<_Page> openDialogThenEnd(WidgetTester tester) async {
      final page = await _pump(tester, _ongoing(), canMinimize: false);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('End this call?'), findsOneWidget);
      // The call ends unanswered while the dialog covers the screen.
      page.bloc.show(const ActiveCallEnded(reason: CallEndReason.noAnswer));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(find.text('End this call?'), findsOneWidget);
      return page;
    }

    testWidgets('a call ending under the dialog closes on Cancel', (
      tester,
    ) async {
      final page = await openDialogThenEnd(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(page.bloc.hangUps, 0);
      await _end(tester);
    });

    testWidgets('a call ending under the dialog closes on End', (tester) async {
      final page = await openDialogThenEnd(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('End call'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('home'), findsOneWidget);
      expect(page.bloc.hangUps, 0);
      await _end(tester);
    });

    testWidgets(
      'a call ending under the dialog closes when Back dismisses it',
      (tester) async {
        await openDialogThenEnd(tester);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(LiveCallPage), findsNothing);
        expect(find.text('home'), findsOneWidget);
        await _end(tester);
      },
    );
  });

  group('auto-enter eligibility', () {
    testWidgets('is allowed on a ringing or running call', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(page.pip.allowedLog, isNotEmpty);
      expect(page.pip.allowedLog.last, isTrue);
      await _end(tester);
    });

    testWidgets('is allowed while an outgoing call rings', (tester) async {
      final page = await _pump(tester, scriptedState(ringing: true));
      expect(page.pip.allowedLog.last, isTrue);
      await _end(tester);
    });

    testWidgets('drops once the call is ending', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(page.pip.allowedLog.last, isTrue);
      page.bloc.show(ActiveCallEnding(call: scriptedCall(), rtc: scriptedRtc));
      await _settle(tester);
      await tester.pump(tick);
      expect(page.pip.allowedLog.last, isFalse);
      await _end(tester);
    });

    testWidgets('is false while the wallet covers the call and returns '
        'after', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(page.pip.allowedLog.last, isTrue);

      await tester.tap(find.byTooltip('Add coins'));
      await _flush(tester);
      expect(find.text('wallet'), findsOneWidget);
      expect(page.pip.allowedLog.last, isFalse);

      page.router.pop();
      await _flush(tester);
      expect(find.text('wallet'), findsNothing);
      expect(page.pip.allowedLog.last, isTrue);
      await _end(tester);
    });

    testWidgets('is false while a gift sheet is open and returns after', (
      tester,
    ) async {
      final call = callRecord({
        ...callJson(
          status: 'ongoing',
          giftOptions: const {
            'can_send': true,
            'max_sendable': 400,
            'reserve_coins': 100,
          },
        ),
        'rate_coins_per_minute': 40,
      });
      final page = await _pump(
        tester,
        _ongoing(
          call: call,
          gift: CallGiftPanel(
            options: call.giftOptions,
            // Loaded, so the sheet has no spinner and the page can settle.
            catalog: const [
              GiftCatalogItem(id: 1, code: 'rose', name: 'Rose', coinPrice: 5),
            ],
            catalogStatus: CallGiftCatalogStatus.loaded,
          ),
        ),
      );
      expect(page.pip.allowedLog.last, isTrue);

      await tester.tap(find.text('Gift'));
      await _flush(tester);
      expect(find.text('Send gift'), findsOneWidget);
      expect(page.pip.allowedLog.last, isFalse);

      await tester.tapAt(const Offset(195, 40));
      await _flush(tester);
      expect(find.text('Send gift'), findsNothing);
      expect(page.pip.allowedLog.last, isTrue);
      await _end(tester);
    });

    testWidgets('is withdrawn when the screen goes away', (tester) async {
      final page = await _pump(tester, _ongoing());
      expect(page.pip.allowedLog.last, isTrue);
      page.router.pop();
      await _flush(tester);
      expect(page.pip.allowedLog.last, isFalse);
      await _end(tester);
    });

    testWidgets('repeated builds do not repeat the answer', (tester) async {
      final page = await _pump(tester, _ongoing());
      final sent = page.pip.allowedLog.length;
      for (var i = 0; i < 5; i++) {
        page.bloc.show(_ongoing(elapsed: 8 + i));
        await _settle(tester);
        await tester.pump(tick);
      }
      expect(page.pip.allowedLog, hasLength(sent));
      await _end(tester);
    });
  });

  group('expanded screen without Picture-in-Picture', () {
    testWidgets('keeps the controls, preview and top bar', (tester) async {
      await _pump(tester, _ongoing());
      expect(_remote, findsOneWidget);
      expect(find.byKey(const ValueKey('local-view')), findsOneWidget);
      expect(find.byTooltip('End call'), findsOneWidget);
      expect(find.text('Mic'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Flip'), findsOneWidget);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.byKey(const ValueKey('call-pip-status')), findsNothing);
      await _end(tester);
    });
  });
}

/// Lets routes, sheets and toasts finish. Not `pumpAndSettle`: a ringing call
/// pulses forever.
Future<void> _flush(WidgetTester tester) async {
  await _settle(tester);
  await tester.pump(const Duration(milliseconds: 450));
  await tester.pump(const Duration(milliseconds: 450));
}
