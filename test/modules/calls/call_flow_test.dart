// New tests: the outgoing start flow (confirmation, coin packs, permissions),
// realtime, session wiring, the repository and the start/hang-up races.
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/composition/session_hooks.dart';
import 'package:luvzy_app/injection_container.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/calls/calls_module.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/domain/repositories/call_repository.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/start_call.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/pages/live_call_page.dart';

import '../../fakes/calls/call_fakes.dart';
import '../../fakes/calls/call_harness.dart';
import '../../fakes/calls/call_widgets.dart';
import '../../fakes/core/fake_http_adapter.dart';
import '../../helpers/pump_app.dart';

final _en = appText;

Future<void> _tapPlace(WidgetTester tester) async {
  await tester.tap(find.text('Place call'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(resetServiceLocator);

  group('start flow', () {
    testWidgets('a call to a member: confirm, then POST callee_id and the '
        'live screen opens', (tester) async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 200, callBody(callJson()))
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      final rig = CallRig(
        api: api,
        withTile: true,
        tileRequest: StartCallRequest.callee(
          1,
          type: CallType.video,
          peerName: 'Mira',
          peerAge: 26,
          rate: 40,
          balance: 600,
        ),
      );
      await rig.pump(tester);
      await _tapPlace(tester);
      expect(find.text('Call Mira?'), findsOneWidget);
      expect(
        find.textContaining('First minute: 40 coins · Available: 600 coins'),
        findsOneWidget,
      );
      await tester.tap(find.text('Start call'));
      await tester.pump(tick);
      await tester.pump(tick);
      await tester.pump(const Duration(milliseconds: 400));
      final body = api.sent('POST', '/calls').single.json;
      expect(body['type'], 'video');
      expect(body['callee_id'], 1);
      expect(body.containsKey('profile_key'), isFalse);
      expect(find.byType(LiveCallPage), findsOneWidget);
      await tester.tap(find.byTooltip('End call'));
      await tester.pumpAndSettle();
      await rig.tearDown(tester);
    });

    testWidgets('a balance below the rate offers coin packs and places no '
        'call', (tester) async {
      final api = GatedHttpAdapter();
      final rig = CallRig(
        api: api,
        withTile: true,
        tileRequest: StartCallRequest.callee(
          1,
          type: CallType.video,
          peerName: 'Mira',
          rate: 40,
          balance: 10,
        ),
      );
      await rig.pump(tester);
      await _tapPlace(tester);
      expect(find.text(_en.callsFlowNotEnoughTitle), findsOneWidget);
      expect(find.textContaining('40 coins'), findsOneWidget);
      await tester.tap(find.text(_en.callsFlowViewPacks));
      await tester.pumpAndSettle();
      expect(find.text('wallet page'), findsOneWidget);
      expect(api.sent('POST', '/calls'), isEmpty);
      await rig.tearDown(tester);
    });

    testWidgets('calling switched off is explained and nothing is offered', (
      tester,
    ) async {
      final api = GatedHttpAdapter();
      final rig = CallRig(api: api, withTile: true);
      api.reply('GET', '/calls/config', 200, {
        'data': {'enabled': false},
      });
      await rig.pump(tester);
      await _tapPlace(tester);
      expect(find.text(_en.callsUnavailableMessage), findsOneWidget);
      expect(find.text(_en.callsConfirmStart), findsNothing);
      expect(api.sent('POST', '/calls'), isEmpty);
      await rig.tearDown(tester);
    });

    testWidgets('closing the confirmation places no call and allows another '
        'request', (tester) async {
      final api = GatedHttpAdapter();
      final rig = CallRig(api: api, withTile: true);
      await rig.pump(tester);
      await _tapPlace(tester);
      await tester.tap(find.text(_en.commonActionCancel));
      await tester.pumpAndSettle();
      expect(rig.bloc.state, const ActiveCallIdle());
      expect(api.sent('POST', '/calls'), isEmpty);
      await _tapPlace(tester);
      expect(find.text(_en.callsConfirmStart), findsOneWidget);
      await tester.tap(find.text(_en.commonActionCancel));
      await tester.pumpAndSettle();
      await rig.tearDown(tester);
    });

    testWidgets('blocked permissions: dialog with a link to the settings', (
      tester,
    ) async {
      final api = GatedHttpAdapter();
      final rig = CallRig(api: api, withTile: true);
      rig.h.permissions.result = CallPermissionResult.permanentlyDenied;
      await rig.pump(tester);
      await _tapPlace(tester);
      await tester.tap(find.text(_en.callsConfirmStart));
      await tester.pumpAndSettle();
      expect(find.text(_en.callsFlowPermissionTitle), findsOneWidget);
      expect(find.text(_en.callsPermissionVideoBlocked), findsOneWidget);
      await tester.tap(find.text(_en.callsFlowOpenSettings));
      await tester.pumpAndSettle();
      expect(rig.h.permissions.settingsOpened, 1);
      expect(api.sent('POST', '/calls'), isEmpty);
      await rig.tearDown(tester);
    });

    testWidgets('denied permissions: an explanatory message', (tester) async {
      final api = GatedHttpAdapter();
      final rig = CallRig(api: api, withTile: true);
      rig.h.permissions.result = CallPermissionResult.denied;
      await rig.pump(tester);
      await _tapPlace(tester);
      await tester.tap(find.text(_en.callsConfirmStart));
      await tester.pumpAndSettle();
      expect(find.text(_en.callsPermissionVideoNeeded), findsOneWidget);
      await rig.tearDown(tester);
    });

    testWidgets('insufficient coins from the server offers coin packs', (
      tester,
    ) async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 422, {
          'message': 'Not enough coins to start this call.',
          'required_coins': 40,
          'balance': 10,
        });
      final rig = CallRig(api: api, withTile: true);
      await rig.pump(tester);
      await _tapPlace(tester);
      await tester.tap(find.text(_en.callsConfirmStart));
      for (var i = 0; i < 10; i++) {
        await tester.pump(tick);
      }
      await tester.pumpAndSettle();
      expect(find.text(_en.callsFlowNotEnoughTitle), findsOneWidget);
      expect(find.text(_en.callsFlowNotEnoughBoth(10, 40)), findsOneWidget);
      await rig.tearDown(tester);
    });
  });

  group('races and server authority', () {
    testWidgets('hanging up while the call is being created withdraws it', (
      tester,
    ) async {
      final api = GatedHttpAdapter()
        ..hold('/calls')
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      final h = CallHarness(adapter: api);
      h.bloc.add(const OutgoingCallRequested(StartCallRequest.random()));
      await tester.pump(tick);
      h.bloc.add(const OutgoingCallConfirmed());
      await tester.pump(tick);
      expect(h.state, isA<ActiveCallStarting>());
      h.bloc.add(const ActiveCallHangUpRequested());
      await tester.pump(tick);
      expect(h.state, isA<ActiveCallEnded>());
      api
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..release('/calls');
      await tester.pump(tick);
      await tester.pump(tick);
      expect(api.sent('POST', '/calls/5/cancel'), hasLength(1));
      expect(h.state, isA<ActiveCallEnded>());
      expect(h.rtc.joined, isFalse);
      await h.close(tester);
    });

    testWidgets('a 401 while ringing ends the call as an expired session', (
      tester,
    ) async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply('GET', '/calls/5', 401, {'message': 'Unauthenticated.'})
        ..reply(
          'POST',
          '/calls/5/cancel',
          200,
          callBody(callJson(status: 'cancelled')),
        );
      final h = CallHarness(adapter: api);
      await h.placeCall(tester);
      await tester.pump(const Duration(seconds: 2));
      expect(
        h.state,
        isA<ActiveCallEnded>().having(
          (s) => s.reason,
          'reason',
          CallEndReason.sessionExpired,
        ),
      );
      expect(endMessageOf(h.state), _en.callsErrorSessionExpired);
      expect(api.sent('POST', '/calls/5/cancel'), isEmpty);
      await h.close(tester);
    });

    testWidgets('the client reports balances and never charges: a heartbeat '
        'answer sets the balance shown', (tester) async {
      final api = GatedHttpAdapter()
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing')),
        )
        ..reply(
          'POST',
          '/calls/5/heartbeat',
          200,
          callBody(
            callJson(
              status: 'ongoing',
              billing: {
                'balance': 123,
                'funded_until': null,
                'seconds_remaining': 40,
                'low_balance': false,
              },
            ),
          ),
        );
      final h = CallHarness(adapter: api);
      await h.acceptCall(tester);
      await tester.pump(const Duration(seconds: 15));
      expect(h.live.balance, 123);
      expect(h.activity, contains(const CallBalanceReported(123)));
      await h.close(tester);
    });

    testWidgets('a realtime calls change polls a ringing call at once', (
      tester,
    ) async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 201, sessionBody(callJson()))
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(callJson(status: 'rejected', endReason: 'rejected')),
        );
      final h = CallHarness(adapter: api);
      await h.placeCall(tester);
      h.serverChanged();
      await tester.pump(const Duration(milliseconds: 350));
      expect(api.sent('GET', '/calls/5'), hasLength(1));
      expect(h.state, isA<ActiveCallEnded>());
      await h.close(tester);
    });

    testWidgets('a realtime calls change polls for incoming calls at once', (
      tester,
    ) async {
      final api = GatedHttpAdapter();
      var polls = 0;
      api.on('GET', '/calls/incoming', (_) {
        polls++;
        return FakeResponse.json(200, {'data': null});
      });
      final h = CallHarness(adapter: api, role: 'girl');
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      expect(polls, 1);
      h.serverChanged();
      await tester.pump(const Duration(milliseconds: 350));
      expect(polls, 2, reason: 'before the 3 s interval');
      await h.close(tester);
    });

    testWidgets('a call ending server-side while ongoing is noticed through '
        'realtime without waiting for a heartbeat', (tester) async {
      final api = GatedHttpAdapter()
        ..reply(
          'POST',
          '/calls/5/accept',
          200,
          sessionBody(callJson(status: 'ongoing', direction: 'incoming')),
        )
        ..reply(
          'GET',
          '/calls/5',
          200,
          callBody(
            callJson(
              status: 'ended',
              direction: 'incoming',
              endReason: 'insufficient_balance',
            ),
          ),
        );
      final h = CallHarness(adapter: api, role: 'girl');
      await h.acceptCall(tester);
      h.serverChanged();
      await tester.pump(const Duration(milliseconds: 350));
      expect(h.state, isA<ActiveCallEnded>());
      expect(api.sent('POST', '/calls/5/end'), isEmpty);
      await h.close(tester);
    });

    testWidgets('ring ended and listening resumed are reported for the '
        "host's online status", (tester) async {
      final api = GatedHttpAdapter();
      var ringing = true;
      api.on(
        'GET',
        '/calls/incoming',
        (_) => FakeResponse.json(200, {
          'data': ringing ? callJson(direction: 'incoming') : null,
        }),
      );
      final h = CallHarness(adapter: api, role: 'girl');
      h.incoming.add(const IncomingCallSessionStarted(canReceive: true));
      await tester.pump(tick);
      expect(h.incoming.state, isA<IncomingCallRinging>());
      ringing = false;
      await tester.pump(const Duration(seconds: 3));
      expect(h.incoming.state, const IncomingCallIdle());
      expect(h.activity, contains(const IncomingListeningResumed()));
      expect(h.activity, contains(const IncomingRingEnded()));
      await h.close(tester);
    });
  });

  group('module wiring', () {
    Future<(GatedHttpAdapter, IncomingCallBloc, CallHarness)> wired(
      WidgetTester tester,
      String role,
    ) async {
      final api = GatedHttpAdapter()
        ..reply('GET', '/calls/incoming', 200, {'data': null});
      final h = CallHarness(adapter: api, role: role);
      sl
        ..registerSingleton<CallRepository>(h.repository)
        ..registerSingleton<IncomingCallBloc>(h.incoming);
      return (api, h.incoming, h);
    }

    testWidgets('only an active girl account listens for incoming calls', (
      tester,
    ) async {
      const module = CallsModule();
      final (api, _, h) = await wired(tester, 'boy');
      await module.onSessionStarted(
        const SessionContext(userId: 1, role: 'boy', isActive: true),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(api.sent('GET', '/calls/incoming'), isEmpty);

      await module.onSessionStarted(
        const SessionContext(userId: 1, role: 'girl', isActive: false),
      );
      await tester.pump(const Duration(seconds: 6));
      expect(api.sent('GET', '/calls/incoming'), isEmpty);

      await module.onSessionStarted(
        const SessionContext(userId: 1, role: 'girl', isActive: true),
      );
      await tester.pump(const Duration(seconds: 3));
      expect(
        api.sent('GET', '/calls/incoming').length,
        greaterThanOrEqualTo(2),
      );
      expect(h.repository.memberRole, 'girl');

      final before = api.sent('GET', '/calls/incoming').length;
      await module.onSessionEnded();
      await tester.pump(const Duration(seconds: 9));
      expect(api.sent('GET', '/calls/incoming').length, before);
      expect(h.repository.memberRole, isNull);
      await h.close(tester);
    });
  });

  group('repository', () {
    test('config is cached for the session and refreshed on demand', () async {
      final api = GatedHttpAdapter();
      final h = CallHarness(adapter: api);
      await h.repository.config();
      await h.repository.config();
      expect(api.sent('GET', '/calls/config'), hasLength(1));
      await h.repository.config(refresh: true);
      expect(api.sent('GET', '/calls/config'), hasLength(2));
      h.repository.updateSession(null);
      await h.repository.config();
      expect(api.sent('GET', '/calls/config'), hasLength(3));
      await h.dispose();
    });

    test('a failed config answer is not cached', () async {
      final api = GatedHttpAdapter();
      final h = CallHarness(adapter: api);
      api.reply('GET', '/calls/config', 503, {'message': 'Paused'});
      await expectLater(h.repository.config(refresh: true), throwsA(anything));
      api.reply('GET', '/calls/config', 200, {
        'data': {'enabled': true, 'heartbeat_interval_seconds': 9},
      });
      final config = await h.repository.config();
      expect(config.enabled, isTrue);
      expect(config.heartbeatIntervalSeconds, 9);
      await h.dispose();
    });

    test('hosts from the video and audio lists are merged', () async {
      final api = GatedHttpAdapter()
        ..on('GET', '/home/random-call-profiles', (request) {
          final video = request.uri.queryParameters['mode'] == 'video';
          return FakeResponse.json(200, {
            'data': [
              {
                'profile_key': 'a',
                'name': 'Meera',
                'age': 25,
                'photo': '/api/mobile/v1/home/random-call-profiles/a/photo',
                'coins_per_minute_video': 40,
                'coins_per_minute_audio': 20,
              },
              if (!video)
                {
                  'profile_key': 'b',
                  'name': 'Kavya',
                  'coins_per_minute_audio': null,
                },
              {'profile_key': '', 'name': 'No key'},
            ],
          });
        });
      final h = CallHarness(adapter: api);
      final profiles = await h.repository.callableProfiles();
      expect(profiles.map((p) => p.profileKey), ['a', 'b']);
      final a = profiles.first;
      expect(a.videoAvailable && a.audioAvailable, isTrue);
      expect(a.videoRate, 40);
      expect(a.audioRate, 20);
      expect(a.photo, startsWith('https://api.test/api/'));
      final b = profiles.last;
      expect(b.audioAvailable, isTrue);
      expect(b.videoAvailable, isFalse);
      expect(b.audioRate, isNull, reason: 'free host');
      await h.dispose();
    });

    test('a failing audio list does not hide the video hosts', () async {
      final api = GatedHttpAdapter()
        ..on('GET', '/home/random-call-profiles', (request) {
          return request.uri.queryParameters['mode'] == 'video'
              ? FakeResponse.json(200, {
                  'data': [
                    {'profile_key': 'a', 'name': 'Meera'},
                  ],
                })
              : FakeResponse.json(500, {'message': 'down'});
        });
      final h = CallHarness(adapter: api);
      final profiles = await h.repository.callableProfiles();
      expect(profiles, hasLength(1));
      expect(profiles.single.videoAvailable, isTrue);
      expect(profiles.single.audioAvailable, isFalse);
      await h.dispose();
    });

    test('StartCall sends a new idempotency key for every request', () async {
      final api = GatedHttpAdapter()
        ..reply('POST', '/calls', 201, sessionBody(callJson()));
      final h = CallHarness(adapter: api);
      final start = StartCall(h.repository);
      await start(type: CallType.video, target: const CallTarget.callee(9));
      await start(type: CallType.audio, target: const CallTarget.profile('k'));
      final sent = api.sent('POST', '/calls').toList();
      expect(
        sent[0].json['idempotency_key'],
        isNot(sent[1].json['idempotency_key']),
      );
      expect(sent[0].json['callee_id'], 9);
      expect(sent[1].json['profile_key'], 'k');
      expect(sent[1].json['type'], 'audio');
      await h.dispose();
    });

    test('history pages and end/token/heartbeat bodies', () async {
      final api = GatedHttpAdapter()
        ..reply('GET', '/calls', 200, {
          'data': [callJson(id: 1, status: 'ended')],
          'meta': {'current_page': 2, 'last_page': 3},
        })
        ..reply(
          'POST',
          '/calls/5/end',
          200,
          callBody(callJson(status: 'ended')),
        )
        ..reply('POST', '/calls/5/token', 200, {
          'data': {'rtc': rtcJson('fresh')},
        });
      final h = CallHarness(adapter: api);
      final page = await h.repository.history(page: 2);
      expect(api.sent('GET', '/calls').single.uri.queryParameters['page'], '2');
      expect(page.hasMore, isTrue);
      expect(page.items.single.id, 1);
      await h.repository.end(5, reason: 'connection_lost');
      expect(
        api.sent('POST', '/calls/5/end').single.json['reason'],
        'connection_lost',
      );
      expect((await h.repository.token(5)).token, 'fresh');
      await h.dispose();
    });
  });
}
