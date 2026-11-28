import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:luvzy_app/app/router/app_router.dart';
import 'package:luvzy_app/app/router/app_routes.dart';
import 'package:luvzy_app/core/network/customer_api.dart';
import 'package:luvzy_app/core/widgets/app_widgets.dart';
import 'package:luvzy_app/features/calls/data/call_background_service.dart';
import 'package:luvzy_app/features/calls/data/call_models.dart';
import 'package:luvzy_app/features/calls/data/call_permissions.dart';
import 'package:luvzy_app/features/calls/data/rtc_engine_gateway.dart';
import 'package:luvzy_app/features/calls/presentation/screens/calls_screen.dart';
import 'package:luvzy_app/features/calls/presentation/state/call_controller.dart';
import 'package:luvzy_app/features/calls/presentation/widgets/call_flow.dart';
import 'package:luvzy_app/features/calls/presentation/widgets/call_visuals.dart';
import 'package:luvzy_app/features/calls/presentation/widgets/incoming_call_host.dart';
import 'package:luvzy_app/features/session/session_controller.dart';
import 'package:luvzy_app/features/wallet/data/razorpay_gateway.dart';

import 'call_controller_test.dart' show callBody, callJson, sessionBody;
import 'support/fakes.dart';

class _FailingJoinRtc extends FakeRtc {
  @override
  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
  }) async => throw StateError('join failed');
}

class _SignOutSession extends FixedSession {
  _SignOutSession({super.profileType});
  void signOut() => state = const SessionState(SessionStatus.unauthenticated);
}

class _Rig {
  _Rig({
    required this.transport,
    String profileType = 'boy',
    FakeRtc? rtcEngine,
  }) : rtc = rtcEngine ?? FakeRtc() {
    transport.reply('GET', '/wallet', 200, {
      'data': {
        'balance': 600,
        'payments': {'enabled': true, 'provider': 'razorpay', 'mode': 'test'},
      },
    });
    container = ProviderContainer(
      overrides: [
        customerApiProvider.overrideWithValue(testApi(transport)),
        sessionControllerProvider.overrideWith(
          () => _SignOutSession(profileType: profileType),
        ),
        rtcEngineFactoryProvider.overrideWithValue(() => rtc),
        callPermissionsProvider.overrideWithValue(FakePermissions()),
        callBackgroundServiceProvider.overrideWithValue(
          FakeBackgroundService(),
        ),
        callConfigProvider.overrideWith(
          (ref) async => const CallConfig(
            enabled: true,
            appId: 'agora-app',
            heartbeatIntervalSeconds: 15,
          ),
        ),
        appRouterProvider.overrideWith((ref) => router),
      ],
    );
  }

  final GatedTransport transport;
  final FakeRtc rtc;
  late final ProviderContainer container;
  final showTile = ValueNotifier<bool>(true);
  final router = GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => const Scaffold(body: Text('home')),
      ),
      GoRoute(
        path: AppRoutes.liveCall,
        builder: (context, state) => const CallPreviewScreen(),
      ),
    ],
  );

  Future<void> pump(WidgetTester tester, {bool withTile = false}) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: withTile ? _tileRouter() : router,
          builder: (context, child) =>
              IncomingCallHost(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
    await tester.pump();
  }

  GoRouter? _tiles;
  GoRouter _tileRouter() => _tiles ??= GoRouter(
    initialLocation: '/home',
    routes: [
      GoRoute(
        path: '/home',
        builder: (context, state) => Scaffold(
          body: ValueListenableBuilder<bool>(
            valueListenable: showTile,
            builder: (context, show, _) =>
                show ? const _CallTile() : const Text('tile gone'),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.liveCall,
        builder: (context, state) => const CallPreviewScreen(),
      ),
    ],
  );

  Future<void> tearDown(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
    showTile.dispose();
  }
}

class _CallTile extends ConsumerWidget {
  const _CallTile();
  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton(
    onPressed: () => startOutgoingCall(
      context,
      ref,
      type: CallType.video,
      target: const CallTarget.random(),
    ),
    child: const Text('Place call'),
  );
}

Future<void> _placeCall(WidgetTester tester) async {
  await tester.tap(find.text('Place call'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Start call'));
  // The sheet closes and the call starts; pumping lets the route push build.
  await tester.pump();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Live-call controller with a scripted state: records hang-ups and hands out
/// coloured stand-ins for the remote and local video views.
class _FakeCall extends ActiveCallController {
  _FakeCall(this.initial);
  final ActiveCallState initial;
  int hangUps = 0;

  @override
  ActiveCallState build() {
    super.build();
    return initial;
  }

  @override
  Future<void> hangUp() async => hangUps++;

  @override
  Widget? remoteView() => state.remoteUid == null
      ? null
      : const ColoredBox(key: ValueKey('remote-view'), color: Colors.teal);

  @override
  Widget? localView() =>
      const ColoredBox(key: ValueKey('local-view'), color: Colors.indigo);
}

CallPayload _payload({
  String type = 'video',
  String direction = 'outgoing',
  bool billable = true,
}) => CallPayload.fromJson({
  'id': 5,
  'type': type,
  'status': 'ongoing',
  'direction': direction,
  'peer': {'id': 9, 'name': 'Ananya', 'age': 24},
  'rate_coins_per_minute': 40,
  'is_billable': billable,
});

ActiveCallState _state({
  CallPhase phase = CallPhase.ongoing,
  String type = 'video',
  String direction = 'outgoing',
  int? remoteUid = 12,
  bool lowBalance = false,
  int? secondsRemaining,
  bool cameraOff = false,
  int elapsed = 7,
}) => ActiveCallState(
  phase: phase,
  call: _payload(type: type, direction: direction),
  balance: 560,
  remoteUid: remoteUid,
  lowBalance: lowBalance,
  secondsRemaining: secondsRemaining,
  cameraOff: cameraOff,
  elapsedSeconds: elapsed,
);

Future<_FakeCall> _pumpLive(
  WidgetTester tester,
  ActiveCallState state, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer(
    overrides: [
      customerApiProvider.overrideWithValue(
        testApi(FakeTransport(), tokens: MemoryTokenStore()),
      ),
      sessionControllerProvider.overrideWith(FixedSession.new),
      activeCallProvider.overrideWith(() => _FakeCall(state)),
      razorpayGatewayProvider.overrideWithValue(FakeRazorpay()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: const CallPreviewScreen(),
      ),
    ),
  );
  await tester.pump();
  return container.read(activeCallProvider.notifier) as _FakeCall;
}

void _liveScreenTests() {
  group('full-screen live call', () {
    testWidgets('ringing shows the avatar and never the remote video', (
      tester,
    ) async {
      // A remote uid is already known, yet nothing may render while ringing.
      await _pumpLive(tester, _state(phase: CallPhase.ringing));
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
      await _pumpLive(tester, _state());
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
      await _pumpLive(
        tester,
        _state(phase: CallPhase.ringing, direction: 'incoming'),
      );
      expect(find.text('CONNECTING'), findsOneWidget);
      expect(find.text('RINGING'), findsNothing);
    });

    testWidgets('an audio call shows the avatar screen with the clock', (
      tester,
    ) async {
      await _pumpLive(tester, _state(type: 'audio', remoteUid: 12));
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
      final call = await _pumpLive(tester, _state());
      expect(call.hangUps, 0);
      await tester.tap(find.byTooltip('End call'));
      await tester.pump();
      expect(call.hangUps, 1);
    });

    testWidgets('the system back button hangs up too', (tester) async {
      final call = await _pumpLive(tester, _state());
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(call.hangUps, 1);
    });

    testWidgets('low balance shows the floating banner', (tester) async {
      await _pumpLive(tester, _state(lowBalance: true, secondsRemaining: 12));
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
      await _pumpLive(tester, _state(lowBalance: true));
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
        await _pumpLive(tester, _state());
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
        await _pumpLive(tester, _state(cameraOff: true));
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
          'ringing': _state(phase: CallPhase.ringing),
          'video + low balance': _state(lowBalance: true, secondsRemaining: 9),
          'video, no remote yet': _state(remoteUid: null),
          'audio + low balance': _state(
            type: 'audio',
            lowBalance: true,
            secondsRemaining: 9,
          ),
          'host': _state(direction: 'incoming'),
        };
        for (final entry in states.entries) {
          await _pumpLive(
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
  GatedTransport incomingTransport(String type) => GatedTransport()
    ..reply('GET', '/calls/incoming', 200, {
      'data': callJson(direction: 'incoming', type: type),
    })
    ..reply(
      'POST',
      '/calls/5/reject',
      200,
      callBody(callJson(status: 'rejected', direction: 'incoming')),
    );

  group('full-screen incoming call', () {
    testWidgets('shows a full-screen ring with Accept and Decline', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final rig = _Rig(
        transport: incomingTransport('video'),
        profileType: 'girl',
      );
      await rig.pump(tester);
      await tester.pump();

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
      await tester.pump();
      await tester.pump();
      expect(rig.transport.sent('POST', '/calls/5/reject'), hasLength(1));
      expect(find.text('Accept'), findsNothing);
      await rig.tearDown(tester);
      semantics.dispose();
    });

    testWidgets('an audio call is announced as audio', (tester) async {
      final rig = _Rig(
        transport: incomingTransport('audio'),
        profileType: 'girl',
      );
      await rig.pump(tester);
      await tester.pump();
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
        final rig = _Rig(
          transport: incomingTransport('video'),
          profileType: 'girl',
        );
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: rig.container,
            child: MaterialApp.router(
              routerConfig: rig.router,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(config.$3)),
                child: IncomingCallHost(
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('Accept'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await rig.tearDown(tester);
      });
    }
  });
}

class _FakeIncoming extends IncomingCallController {
  @override
  CallPayload? build() => null;
  void ring(CallPayload call) => state = call;
}

Future<void> _checkPreviewCorners(WidgetTester tester, Size size) async {
  await _pumpLive(
    tester,
    _state(lowBalance: true, secondsRemaining: 12),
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

      await _pumpLive(
        tester,
        _state(phase: CallPhase.ringing, remoteUid: null),
      );
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      await _pumpLive(tester, _state(type: 'audio'));
      expect(find.byType(SoundWave), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('the ripple runs while ringing and stops once connected', (
      tester,
    ) async {
      await _pumpLive(
        tester,
        _state(phase: CallPhase.ringing, remoteUid: null),
      );
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      // Connected but still waiting for the other video: no ripple.
      await _pumpLive(tester, _state(remoteUid: null));
      expect(find.byKey(const ValueKey('call-center-avatar')), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      // Audio: only the sound wave animates.
      await _pumpLive(tester, _state(type: 'audio'));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('the audio clock is not in a live region', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pumpLive(tester, _state(type: 'audio'));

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
      await _pumpLive(
        tester,
        _state(lowBalance: true, secondsRemaining: 12),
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
      final container = ProviderContainer(
        overrides: [
          customerApiProvider.overrideWithValue(
            testApi(FakeTransport(), tokens: MemoryTokenStore()),
          ),
          sessionControllerProvider.overrideWith(FixedSession.new),
          incomingCallProvider.overrideWith(_FakeIncoming.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(body: TextField(focusNode: focus)),
            builder: (context, child) =>
                IncomingCallHost(child: child ?? const SizedBox.shrink()),
          ),
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(focus.hasFocus, isTrue);

      (container.read(incomingCallProvider.notifier) as _FakeIncoming).ring(
        _payload(direction: 'incoming'),
      );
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
      final container = ProviderContainer(
        overrides: [
          customerApiProvider.overrideWithValue(
            testApi(FakeTransport(), tokens: MemoryTokenStore()),
          ),
          sessionControllerProvider.overrideWith(FixedSession.new),
          incomingCallProvider.overrideWith(_FakeIncoming.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: const Scaffold(body: SizedBox.expand()),
            builder: (context, child) =>
                IncomingCallHost(child: child ?? const SizedBox.shrink()),
          ),
        ),
      );
      (container.read(incomingCallProvider.notifier) as _FakeIncoming).ring(
        _payload(direction: 'incoming'),
      );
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
      final transport = GatedTransport()..hold('/calls');
      final rig = _Rig(transport: transport);
      await rig.pump(tester, withTile: true);
      await _placeCall(tester);

      // The call is still being created, but its screen is already up.
      expect(rig.container.read(activeCallProvider).phase, CallPhase.starting);
      expect(find.byType(CallPreviewScreen), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);

      // The tile that launched the call unmounts while it is placed.
      rig.showTile.value = false;
      await tester.pump();

      transport
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        )
        ..release('/calls');
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(rig.rtc.joined, isTrue);
      expect(rig.container.read(activeCallProvider).phase, CallPhase.ringing);
      expect(find.byType(CallPreviewScreen), findsOneWidget);

      // The member can still end the call from that screen.
      await tester.tap(find.byTooltip('End call'));
      await tester.pumpAndSettle();
      expect(transport.sent('POST', '/calls/5/cancel'), hasLength(1));
      expect(find.byType(CallPreviewScreen), findsNothing);
      await rig.tearDown(tester);
    },
  );

  testWidgets('F6: the live screen has one speaker button that toggles', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final transport = GatedTransport()
      ..reply('POST', '/calls', 201, sessionBody(callJson()))
      ..reply('GET', '/calls/5', 200, callBody(callJson()))
      ..reply(
        'POST',
        '/calls/5/cancel',
        200,
        callBody(callJson(status: 'cancelled')),
      );
    final rig = _Rig(transport: transport);
    await rig.pump(tester, withTile: true);
    await _placeCall(tester);
    expect(find.byType(CallPreviewScreen), findsOneWidget);

    // Video calls start on the loudspeaker.
    expect(find.byIcon(Icons.volume_up_outlined), findsOneWidget);
    expect(find.bySemanticsLabel('Speaker on'), findsOneWidget);
    expect(find.text('Speaker'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_up_outlined));
    await tester.pump();
    expect(rig.rtc.speakerOn, isFalse);
    expect(find.byIcon(Icons.volume_down_outlined), findsOneWidget);
    // The button's spoken label and the visible caption both say it.
    expect(find.bySemanticsLabel('Speaker off'), findsWidgets);
    expect(find.text('Speaker off'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.volume_down_outlined));
    await tester.pump();
    expect(rig.rtc.speakerOn, isTrue);

    await tester.tap(find.byTooltip('End call'));
    await tester.pumpAndSettle();
    expect(find.byType(CallPreviewScreen), findsNothing);
    await rig.tearDown(tester);
    semantics.dispose();
  });

  testWidgets(
    'M1: a refused call closes the live screen and the reason is shown',
    (tester) async {
      final transport = GatedTransport()..hold('/calls');
      final rig = _Rig(transport: transport);
      await rig.pump(tester, withTile: true);
      await _placeCall(tester);
      expect(find.byType(CallPreviewScreen), findsOneWidget);

      transport
        ..reply('POST', '/calls', 503, {'message': 'Calls are paused.'})
        ..release('/calls');
      await tester.pumpAndSettle();

      expect(find.byType(CallPreviewScreen), findsNothing);
      expect(find.text('Calls are paused.'), findsOneWidget);
      expect(rig.container.read(activeCallProvider).phase, CallPhase.idle);
      await rig.tearDown(tester);
    },
  );

  testWidgets(
    'M1: accepting an incoming call opens the live screen before the join',
    (tester) async {
      final transport = GatedTransport()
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
      final rig = _Rig(transport: transport, profileType: 'girl');
      await rig.pump(tester);
      await tester.pump();
      expect(find.text('Accept'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CallPreviewScreen), findsOneWidget);
      expect(find.text('RINGING'), findsOneWidget);

      transport
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..release('/calls/5/accept');
      await tester.pump();
      await tester.pump();
      expect(rig.rtc.joined, isTrue);
      expect(rig.container.read(activeCallProvider).phase, CallPhase.ongoing);
      expect(find.byType(CallPreviewScreen), findsOneWidget);

      await tester.tap(find.byTooltip('End call'));
      await tester.pumpAndSettle();
      expect(find.byType(CallPreviewScreen), findsNothing);
      await rig.tearDown(tester);
    },
  );

  testWidgets(
    'M3: a join that fails before the screen is shown leaves with the reason',
    (tester) async {
      final transport = GatedTransport()
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      final rig = _Rig(transport: transport, rtcEngine: _FailingJoinRtc());
      await rig.pump(tester, withTile: true);
      await _placeCall(tester);
      await tester.pumpAndSettle();

      expect(find.byType(CallPreviewScreen), findsNothing);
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
      final transport = GatedTransport()
        ..reply('GET', '/calls/incoming', 200, {
          'data': callJson(direction: 'incoming'),
        })
        ..hold('/calls/incoming');
      final rig = _Rig(transport: transport, profileType: 'girl');
      rig.container.listen(incomingCallProvider, (_, __) {});
      await tester.pump();
      expect(
        transport.started.where((p) => p == '/calls/incoming'),
        hasLength(1),
      );

      (rig.container.read(sessionControllerProvider.notifier)
              as _SignOutSession)
          .signOut();
      await tester.pump();
      transport.release('/calls/incoming');
      await tester.pump();
      await tester.pump();

      expect(rig.container.read(incomingCallProvider), isNull);
      await tester.pump(const Duration(seconds: 9));
      expect(
        transport.started.where((p) => p == '/calls/incoming'),
        hasLength(1),
      );
      rig.container.dispose();
      rig.showTile.dispose();
    },
  );
}
