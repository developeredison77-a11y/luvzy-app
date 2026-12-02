// Port of test/call_live_screen_test.dart (live screen, incoming ring,
// follow-ups, M1/M3/M4/F6 flows) plus the live-call part of
// test/screens_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/core/api/media_auth.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_state.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_visuals.dart';
import 'package:luvzy_app/shared/style/app_theme.dart';
import 'package:luvzy_app/shared/widgets/error_note.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../helpers/pump_app.dart';

Future<void> _placeCall(WidgetTester tester) async {
  await tester.tap(find.text('Place call'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Start call'));
  // The sheet closes and the call starts; pumping lets the route push build.
  await tester.pump(tick);
  await tester.pump(tick);
  await tester.pump(const Duration(milliseconds: 400));
}

GatedHttpAdapter _incomingApi(String type) => GatedHttpAdapter()
  ..reply('GET', '/calls/incoming', 200, {
    'data': callJson(direction: 'incoming', type: type),
  })
  ..reply(
    'POST',
    '/calls/5/reject',
    200,
    callBody(callJson(status: 'rejected', direction: 'incoming')),
  );

/// A girl's rig that is listening for calls.
Future<CallRig> _ringingRig(
  WidgetTester tester,
  GatedHttpAdapter api, {
  double textScale = 1,
}) async {
  final rig = CallRig(api: api, role: 'girl');
  rig.incoming.add(const IncomingCallSessionStarted(canReceive: true));
  await rig.pump(tester, textScale: textScale);
  await tester.pump(tick);
  return rig;
}

void _liveScreenTests() {
  group('full-screen live call', () {
    testWidgets('ringing shows the avatar and never the remote video', (
      tester,
    ) async {
      // A remote uid is already known, yet nothing may render while ringing.
      await pumpLive(tester, scriptedState(ringing: true));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(find.byKey(const ValueKey('remote-view')), findsNothing);
      expect(find.text('RINGING'), findsOneWidget);
      expect(find.text('Calling Ananya…'), findsOneWidget);
      expect(find.text('Waiting for them to answer'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a connected video call shows the remote video full-bleed', (
      tester,
    ) async {
      await pumpLive(tester, scriptedState());
      final remote = find.byKey(const ValueKey('remote-view'));
      expect(remote, findsOneWidget);
      expect(tester.getSize(remote), const Size(390, 844));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsNothing);
      expect(find.text('LIVE'), findsOneWidget);
      expect(find.text('Age 24 · 00:07 · 40 coins/min'), findsOneWidget);
      expect(find.text('560 coins left · 40/min'), findsOneWidget);
    });

    testWidgets('an incoming call that is still connecting says CONNECTING', (
      tester,
    ) async {
      await pumpLive(
        tester,
        scriptedState(ringing: true, direction: 'incoming'),
      );
      expect(find.text('CONNECTING'), findsOneWidget);
      expect(find.text('RINGING'), findsNothing);
    });

    testWidgets('an audio call shows the avatar screen with the clock', (
      tester,
    ) async {
      await pumpLive(tester, scriptedState(type: 'audio', remoteUid: 12));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(find.byKey(const ValueKey('remote-view')), findsNothing);
      expect(find.byKey(const ValueKey('local-preview')), findsNothing);
      expect(find.text('Ananya · Audio call'), findsOneWidget);
      expect(find.text('Audio call in progress'), findsOneWidget);
      expect(find.text('00:07'), findsOneWidget);
      expect(find.byType(SoundWave), findsOneWidget);
      expect(find.text('Camera'), findsNothing);
      expect(find.text('Flip'), findsNothing);
      expect(find.byTooltip('End call'), findsOneWidget);
    });

    testWidgets('the End call button hangs up', (tester) async {
      final call = await pumpLive(tester, scriptedState());
      expect(call.hangUps, 0);
      await tester.tap(find.byTooltip('End call'));
      await tester.pump();
      expect(call.hangUps, 1);
    });

    testWidgets('the system back button hangs up too', (tester) async {
      final call = await pumpLive(tester, scriptedState());
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(call.hangUps, 1);
    });

    testWidgets('low balance shows the floating banner', (tester) async {
      await pumpLive(
        tester,
        scriptedState(lowBalance: true, secondsRemaining: 12),
      );
      expect(find.text('Low balance'), findsOneWidget);
      expect(
        find.text(
          'Your next minute cannot be paid. The call ends in 12s unless you add coins.',
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Add coins'), findsOneWidget);
    });

    testWidgets('low balance without a countdown uses the fallback text', (
      tester,
    ) async {
      await pumpLive(tester, scriptedState(lowBalance: true));
      expect(
        find.text(
          'Your balance may not cover the next minute. Add coins to keep talking.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'the local preview drags, stays on screen and snaps to a corner',
      (tester) async {
        await pumpLive(tester, scriptedState());
        const screen = Rect.fromLTWH(0, 0, 390, 844);
        final preview = find.byKey(const ValueKey('local-preview'));
        expect(find.byKey(const ValueKey('local-view')), findsOneWidget);
        final start = tester.getRect(preview);
        expect(start.right, greaterThan(screen.width / 2));
        expect(start.top, lessThan(screen.height / 2));

        // Far beyond the screen edge: it is clamped while the finger is down.
        final gesture = await tester.startGesture(start.center);
        await gesture.moveBy(const Offset(-900, 1600));
        await tester.pump();
        final held = tester.getRect(preview);
        expect(screen.contains(held.topLeft), isTrue);
        expect(screen.contains(held.bottomRight), isTrue);
        expect(held.left, lessThan(start.left));
        expect(held.top, greaterThan(start.top));

        // Released near the bottom-left: it settles in that corner.
        await gesture.up();
        await tester.pumpAndSettle();
        final end = tester.getRect(preview);
        expect(screen.contains(end.topLeft), isTrue);
        expect(screen.contains(end.bottomRight), isTrue);
        expect(end.left, lessThan(screen.width / 2));
        expect(end.center.dy, greaterThan(screen.height / 2));
      },
    );

    testWidgets(
      'the local preview shows a placeholder when the camera is off',
      (tester) async {
        await pumpLive(tester, scriptedState(cameraOff: true));
        expect(find.byKey(const ValueKey('local-preview')), findsOneWidget);
        expect(find.byKey(const ValueKey('local-view')), findsNothing);
        expect(find.byIcon(Icons.videocam_off_outlined), findsWidgets);
      },
    );

    for (final config in [
      ('phone 360x640', const Size(360, 640), 1.0),
      ('phone 360x640 at 1.3x text', const Size(360, 640), 1.3),
      ('phone 360x640 at 1.6x text', const Size(360, 640), 1.6),
      ('phone 390x844', const Size(390, 844), 1.0),
      ('tablet landscape', const Size(1024, 768), 1.0),
      ('phone landscape at 1.3x text', const Size(800, 360), 1.3),
    ]) {
      testWidgets('no overflow: ${config.$1}', (tester) async {
        final states = {
          'ringing': scriptedState(ringing: true),
          'video + low balance': scriptedState(
            lowBalance: true,
            secondsRemaining: 9,
          ),
          'video, no remote yet': scriptedState(remoteUid: null),
          'audio + low balance': scriptedState(
            type: 'audio',
            lowBalance: true,
            secondsRemaining: 9,
          ),
          'host': scriptedState(direction: 'incoming'),
        };
        for (final entry in states.entries) {
          await pumpLive(
            tester,
            entry.value,
            size: config.$2,
            textScale: config.$3,
          );
          expect(
            tester.takeException(),
            isNull,
            reason: '${entry.key} on ${config.$1}',
          );
          await tester.pumpWidget(const SizedBox.shrink());
        }
      });
    }
  });
}

void _incomingScreenTests() {
  group('full-screen incoming call', () {
    testWidgets('shows a full-screen ring with Accept and Decline', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final rig = await _ringingRig(tester, _incomingApi('video'));

      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      expect(find.text('INCOMING VIDEO CALL'), findsOneWidget);
      expect(find.text('Ananya, 24'), findsOneWidget);
      expect(find.byKey(const ValueKey('incoming-avatar')), findsOneWidget);
      expect(
        find.text(
          'Ananya is calling you on LUVZY. Your microphone and camera start when you accept.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('^Incoming video call from Ananya')),
        findsOneWidget,
      );
      // It covers the whole screen rather than sitting in a bottom sheet.
      expect(tester.getSize(find.byType(CallBackdrop)), const Size(390, 844));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Decline'));
      await tester.pump(tick);
      await tester.pump(tick);
      expect(rig.api.sent('POST', '/calls/5/reject'), hasLength(1));
      expect(find.text('Accept'), findsNothing);
      await rig.tearDown(tester);
      semantics.dispose();
    });

    testWidgets('an audio call is announced as audio', (tester) async {
      final rig = await _ringingRig(tester, _incomingApi('audio'));
      expect(find.text('INCOMING AUDIO CALL'), findsOneWidget);
      expect(find.byIcon(Icons.call), findsOneWidget);
      expect(
        find.text(
          'Ananya is calling you on LUVZY. Your microphone starts when you accept.',
        ),
        findsOneWidget,
      );
      await rig.tearDown(tester);
    });

    for (final config in [
      ('phone 360x640', const Size(360, 640), 1.0),
      ('phone 360x640 at 1.3x text', const Size(360, 640), 1.3),
      ('phone 360x640 at 1.6x text', const Size(360, 640), 1.6),
      ('tablet landscape', const Size(1024, 768), 1.0),
      ('phone landscape at 1.3x text', const Size(800, 360), 1.3),
    ]) {
      testWidgets('no overflow: ${config.$1}', (tester) async {
        tester.view.physicalSize = config.$2;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final rig = await _ringingRig(
          tester,
          _incomingApi('video'),
          textScale: config.$3,
        );
        expect(find.text('Accept'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await rig.tearDown(tester);
      });
    }
  });
}

Future<void> _checkPreviewCorners(WidgetTester tester, Size size) async {
  await pumpLive(
    tester,
    scriptedState(lowBalance: true, secondsRemaining: 12),
    size: size,
  );
  // Let the overlay sections be measured before the preview is placed.
  await tester.pump();
  await tester.pump();
  final screen = Offset.zero & size;
  final pill = tester.getRect(find.byKey(const ValueKey('coin-pill')));
  final banner = tester.getRect(find.byType(StateNote));
  final controls = [
    for (final e in find.byType(CallRoundButton).evaluate())
      tester.getRect(find.byElementPredicate((x) => x == e)),
  ];
  final preview = find.byKey(const ValueKey('local-preview'));
  final targets = {
    'top-left': const Offset(20, 20),
    'top-right': Offset(size.width - 20, 20),
    'bottom-left': Offset(20, size.height - 20),
    'bottom-right': Offset(size.width - 20, size.height - 20),
  };
  for (final entry in targets.entries) {
    final start = tester.getRect(preview).center;
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(entry.value - start);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final rect = tester.getRect(preview);
    final where = '${entry.key} at ${size.width}x${size.height}';
    expect(screen.contains(rect.topLeft), isTrue, reason: where);
    expect(screen.contains(rect.bottomRight), isTrue, reason: where);
    expect(rect.overlaps(pill), isFalse, reason: 'coin pill, $where');
    expect(rect.overlaps(banner), isFalse, reason: 'banner, $where');
    for (final c in controls) {
      expect(rect.overlaps(c), isFalse, reason: 'controls, $where');
    }
  }
}

/// The ring host over a plain home, with a ring that is scripted.
Future<ScriptedIncomingCallBloc> _pumpScriptedRing(
  WidgetTester tester,
  Widget home,
) async {
  final h = CallHarness(role: 'girl');
  final incoming = ScriptedIncomingCallBloc(h);
  final navigatorKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: navigatorKey,
    routes: [GoRoute(path: '/', builder: (context, state) => home)],
  );
  addTearDown(() {
    router.dispose();
    incoming.close();
    h.dispose();
  });
  await tester.pumpWidget(
    RepositoryProvider<MediaAuth>.value(
      value: testMediaAuth(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ActiveCallBloc>.value(value: h.bloc),
          BlocProvider<IncomingCallBloc>.value(value: incoming),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          supportedLocales: const [Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
          builder: (context, child) => IncomingCallHost(
            router: router,
            navigatorKey: navigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return incoming;
}

void _followUpTests() {
  group('call screen follow-ups', () {
    testWidgets('reduced motion: ripple and wave do not animate', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );

      await pumpLive(tester, scriptedState(ringing: true, remoteUid: null));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpLive(tester, scriptedState(type: 'audio'));
      expect(find.byType(SoundWave), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the ripple runs while ringing and stops once connected', (
      tester,
    ) async {
      await pumpLive(tester, scriptedState(ringing: true, remoteUid: null));
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      // Connected but still waiting for the other video: no ripple.
      await pumpLive(tester, scriptedState(remoteUid: null));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      // Audio: only the sound wave animates.
      await pumpLive(tester, scriptedState(type: 'audio'));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('the audio clock is not in a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpLive(tester, scriptedState(type: 'audio'));

      bool live(SemanticsNode node) =>
          node.getSemanticsData().hasFlag(SemanticsFlag.isLiveRegion);

      final clock = tester.getSemantics(
        find.byKey(const ValueKey('audio-clock-semantics')),
      );
      expect(clock.label, 'Call duration');
      expect(clock.value, '00:07');
      for (SemanticsNode? n = clock; n != null; n = n.parent) {
        expect(live(n), isFalse);
      }

      // The status text stays a live region.
      var statusIsLive = false;
      for (
        SemanticsNode? n = tester.getSemantics(
          find.text('Audio call in progress'),
        );
        n != null;
        n = n.parent
      ) {
        statusIsLive = statusIsLive || live(n);
      }
      expect(statusIsLive, isTrue);
      semantics.dispose();
    });

    testWidgets(
      'preview corners clear the pill, banner and controls (390x844)',
      (tester) => _checkPreviewCorners(tester, const Size(390, 844)),
    );

    testWidgets(
      'preview corners clear the pill, banner and controls (844x390)',
      (tester) => _checkPreviewCorners(tester, const Size(844, 390)),
    );

    testWidgets('preview corners clear the sections on 360x640 at 1.3x text', (
      tester,
    ) async {
      await pumpLive(
        tester,
        scriptedState(lowBalance: true, secondsRemaining: 12),
        size: const Size(360, 640),
        textScale: 1.3,
      );
      await tester.pump();
      await tester.pump();
      final preview = find.byKey(const ValueKey('local-preview'));
      final pill = tester.getRect(find.byKey(const ValueKey('coin-pill')));
      final banner = tester.getRect(find.byType(StateNote));
      for (final target in const [Offset(20, 20), Offset(340, 620)]) {
        final start = tester.getRect(preview).center;
        final gesture = await tester.startGesture(start);
        await gesture.moveBy(target - start);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        final rect = tester.getRect(preview);
        expect(rect.overlaps(pill), isFalse);
        expect(rect.overlaps(banner), isFalse);
      }
    });

    testWidgets('a ring unfocuses a focused text field', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final incoming = await _pumpScriptedRing(
        tester,
        Scaffold(body: TextField(focusNode: focus)),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focus.hasFocus, isTrue);

      incoming.ring(scriptedCall(direction: 'incoming'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Accept'), findsOneWidget);
      expect(focus.hasFocus, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('the incoming buttons stay above an open keyboard', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.reset);
      final incoming = await _pumpScriptedRing(
        tester,
        const Scaffold(body: SizedBox.expand()),
      );
      incoming.ring(scriptedCall(direction: 'incoming'));
      await tester.pump();
      await tester.pump();
      expect(
        tester.getRect(find.text('Accept')).bottom,
        lessThanOrEqualTo(844 - 320),
      );
      expect(
        tester.getRect(find.text('Decline')).bottom,
        lessThanOrEqualTo(844 - 320),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

void main() {
  _liveScreenTests();
  _incomingScreenTests();
  _followUpTests();

  testWidgets(
    'M1: the live call screen opens at once and outlives the launching tile',
    (tester) async {
      final api = GatedHttpAdapter()..hold('/calls');
      final rig = CallRig(api: api, withTile: true);
      await rig.pump(tester);
      await _placeCall(tester);

      // The call is still being created, but its screen is already up.
      expect(rig.bloc.state, isA<ActiveCallStarting>());
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);

      // The tile that launched the call unmounts while it is placed.
      rig.showTile.value = false;
      await tester.pump();

      api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        )
        ..release('/calls');
      await tester.pump(tick);
      await tester.pump(tick);

      expect(tester.takeException(), isNull);
      expect(rig.rtc.joined, isTrue);
      expect(rig.bloc.state, isA<ActiveCallRinging>());
      expect(find.byType(LiveCallPage), findsOneWidget);

      // The member can still end the call from that screen.
      await tester.tap(find.byTooltip('End call'));
      await tester.pumpAndSettle();
      expect(api.sent('POST', '/calls/5/cancel'), hasLength(1));
      expect(find.byType(LiveCallPage), findsNothing);
      await rig.tearDown(tester);
    },
  );

  testWidgets('F6: the live screen has one speaker button that toggles', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final api = GatedHttpAdapter()
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(status: 'cancelled')),
      );
    final rig = CallRig(api: api, withTile: true);
    await rig.pump(tester);
    await _placeCall(tester);
    expect(find.byType(LiveCallPage), findsOneWidget);

    // Video calls start on the loudspeaker.
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    expect(find.bySemanticsLabel('Speaker on'), findsOneWidget);
    expect(find.text('Speaker'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_outlined));
    await tester.pump(tick);
    expect(rig.rtc.speakerOn, isFalse);
    expect(find.byIcon(Icons.volume_down_outlined), findsOneWidget);
    // The button's spoken label and the visible caption both say it.
    expect(find.bySemanticsLabel('Speaker off'), findsWidgets);
    expect(find.text('Speaker off'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_down_outlined));
    await tester.pump(tick);
    expect(rig.rtc.speakerOn, isTrue);

    await tester.tap(find.byTooltip('End call'));
    await tester.pumpAndSettle();
    expect(find.byType(LiveCallPage), findsNothing);
    await rig.tearDown(tester);
    semantics.dispose();
  });

  testWidgets(
    'M1: a refused call closes the live screen and the reason is shown',
    (tester) async {
      final api = GatedHttpAdapter()..hold('/calls');
      final rig = CallRig(api: api, withTile: true);
      await rig.pump(tester);
      await _placeCall(tester);
      expect(find.byType(LiveCallPage), findsOneWidget);

      api
        ..reply('POST', '/calls', 503, {'message': 'Calls are paused.'})
        ..release('/calls');
      await tester.pumpAndSettle();

      expect(find.byType(LiveCallPage), findsNothing);
      expect(find.text('Calls are paused.'), findsOneWidget);
      expect(rig.bloc.state, const ActiveCallIdle());
      await rig.tearDown(tester);
    },
  );

  testWidgets(
    'M1: accepting an incoming call opens the live screen before the join',
    (tester) async {
      final api = GatedHttpAdapter()
        ..reply('GET', '/calls/incoming', 200, {
          'data': callJson(direction: 'incoming'),
        })
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(callJson(status: 'ongoing')),
        )
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..hold('/calls/5/accept');
      final rig = await _ringingRig(tester, api);
      expect(find.text('Accept'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pump(tick);
      await tester.pump(tick);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(LiveCallPage), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);

      api
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..release('/calls/5/accept');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(rig.rtc.joined, isTrue);
      expect(rig.bloc.state, isA<ActiveCallOngoing>());
      expect(find.byType(LiveCallPage), findsOneWidget);

      await tester.tap(find.byTooltip('End call'));
      await tester.pumpAndSettle();
      expect(find.byType(LiveCallPage), findsNothing);
      await rig.tearDown(tester);
    },
  );

  testWidgets(
    'M3: a join that fails before the screen is shown leaves with the reason',
    (tester) async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      final rig = CallRig(api: api, rtc: FailingJoinRtc(), withTile: true);
      await rig.pump(tester);
      await _placeCall(tester);
      await tester.pumpAndSettle();

      expect(find.byType(LiveCallPage), findsNothing);
      expect(
        find.text(
          'The call could not connect. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      await rig.tearDown(tester);
    },
  );

  testWidgets(
    'M4: an incoming poll that was in flight at sign-out is dropped',
    (tester) async {
      final api = GatedHttpAdapter()
        ..reply('GET', '/calls/incoming', 200, {
          'data': callJson(direction: 'incoming'),
        })
        ..hold('/calls/incoming');
      final h = CallHarness(adapter: api, role: 'girl');
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      expect(api.started.where((p) => p == '/calls/incoming'), hasLength(1));

      h.incoming.add(const IncomingCallSessionEnded());
      await tester.pump(tick);
      api.release('/calls/incoming');
      await tester.pump(tick);
      await tester.pump(tick);

      expect(h.incoming.state, const IncomingCallIdle());
      await tester.pump(const Duration(seconds: 9));
      expect(api.started.where((p) => p == '/calls/incoming'), hasLength(1));
      await h.close(tester);
    },
  );

  // From test/screens_test.dart.
  testWidgets(
    'live call screen renders the ringing state from controller state',
    (tester) async {
      await pumpLive(tester, scriptedState(ringing: true, elapsed: 0));
      expect(find.text('Ananya · Video call'), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);
      expect(find.text('Calling Ananya…'), findsOneWidget);
      expect(find.text('560 coins left · 40/min'), findsOneWidget);
      expect(find.text('Mic'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('Flip'), findsOneWidget);
      expect(find.text('+1 min'), findsNothing);
      expect(find.byTooltip('End call'), findsOneWidget);
    },
  );
}
