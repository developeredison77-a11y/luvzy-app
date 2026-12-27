import 'dart:async';

// ignore: depend_on_referenced_packages
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luvzy_app/core/api/api_support.dart';
import 'package:luvzy_app/core/api/session_signal.dart';
import 'package:luvzy_app/core/config/app_env.dart';
import 'package:luvzy_app/core/lifecycle/app_lifecycle.dart';
import 'package:luvzy_app/core/realtime/realtime_hub.dart';
import 'package:luvzy_app/core/realtime/reverb_client.dart';
import 'package:luvzy_app/core/text/text.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_bloc.dart';
import 'package:luvzy_app/modules/app_status/gate/presentation/bloc/app_status_state.dart';
import 'package:luvzy_app/modules/calls/data/datasources/call_remote_data_source.dart';
import 'package:luvzy_app/modules/calls/data/models/call_models.dart';
import 'package:luvzy_app/modules/calls/data/repositories/call_repository_impl.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_record.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_target.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/accept_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/end_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/cancel_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_config.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_history.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_call_member_role.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_incoming_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/clear_call_history.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/hide_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/open_call_permission_settings.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/rate_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/reject_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/renew_call_token.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/get_gift_catalog.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/respond_to_call_gift_request.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/report_call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/request_call_permissions.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/send_call_gift.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/send_call_heartbeat.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/skip_call_rating.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/start_call.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_activity.dart';
import 'package:luvzy_app/modules/calls/domain/usecases/watch_call_changes.dart';
import 'package:luvzy_app/modules/calls/call_dock/presentation/bloc/call_dock_bloc.dart';
import 'package:luvzy_app/modules/calls/call_summary/presentation/bloc/call_summary_bloc.dart';
import 'package:luvzy_app/modules/calls/calls/presentation/bloc/calls_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_bloc.dart';
import 'package:luvzy_app/modules/calls/incoming/presentation/bloc/incoming_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_event.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/active_call_state.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/bloc/call_pip_bloc.dart';
import 'package:luvzy_app/modules/calls/live_call/presentation/widgets/call_messages.dart';

import '../core/fake_http_adapter.dart';
import '../core/fake_reverb_client.dart';
import '../core/memory_token_store.dart';
import 'call_fakes.dart';

Map<String, Object?> callJson({
  int id = 5,
  String status = 'ringing',
  String direction = 'outgoing',
  String type = 'video',
  String? endReason,
  Map<String, Object?>? billing,
  int duration = 0,
  bool billable = true,
  Map<String, Object?>? earnings,
  Map<String, Object?>? gifts,
  Map<String, Object?>? giftOptions,
  Map<String, Object?>? giftRequest,
  Map<String, Object?>? rating,
  bool answered = false,
  int billedMinutes = 0,
  int coinsCharged = 0,
  int? answeredAtMs,
  int? serverTimeMs,
}) => {
  'id': id,
  'type': type,
  'mode': 'direct',
  'status': status,
  'direction': direction,
  'peer': {'id': 9, 'name': 'Ananya', 'age': 24, 'photo': null, 'role': 'girl'},
  'rate_coins_per_minute': 40,
  'is_billable': billable,
  'billed_minutes': billedMinutes,
  'coins_charged': coinsCharged,
  'created_at': '2026-11-19T10:00:00+00:00',
  'ring_expires_at': '2026-11-19T10:00:45+00:00',
  // Ongoing calls carry no answer time unless asked, so their timer counts
  // locally (an answer time anchors it to the server clock instead).
  'answered_at': answered ? '2026-11-19T10:00:05+00:00' : null,
  'ended_at': status == 'ended' ? '2026-11-19T10:02:20+00:00' : null,
  'duration_seconds': duration,
  if (answeredAtMs != null) 'answered_at_ms': answeredAtMs,
  if (serverTimeMs != null) 'server_time_ms': serverTimeMs,
  'end_reason': endReason,
  'billing': billing,
  'earnings': earnings,
  if (gifts != null) 'gifts': gifts,
  if (giftOptions != null) 'gift_options': giftOptions,
  if (giftRequest != null) 'gift_request': giftRequest,
  if (rating != null) 'rating': rating,
};

/// One gift of the catalog as the server lists it.
Map<String, Object?> giftJson({
  int id = 1,
  String code = 'rose',
  String name = 'Rose',
  int price = 5,
  String? imageUrl,
}) => {
  'id': id,
  'code': code,
  'name': name,
  'coin_price': price,
  'image_url': imageUrl,
};

/// The catalog most tests run with: 5, 10, 100 and 500 coins.
List<Map<String, Object?>> defaultGifts() => [
  giftJson(),
  giftJson(id: 2, code: 'bouquet', name: 'Bouquet', price: 10),
  giftJson(id: 3, code: 'ring', name: 'Ring', price: 100),
  giftJson(id: 4, code: 'crown', name: 'Crown', price: 500),
];

/// The `GET /calls/gift-catalog` body.
Map<String, Object?> giftCatalogBody([List<Map<String, Object?>>? gifts]) => {
  'data': {'gifts': gifts ?? defaultGifts(), 'reserve_coins': 100},
};

/// A gift request as the server reports it (the Ring by default).
Map<String, Object?> giftRequestJson({
  int id = 7,
  int giftId = 3,
  String name = 'Ring',
  int coins = 100,
  String? imageUrl,
  bool mine = false,
  int expiresInSeconds = 58,
}) => {
  'id': id,
  'gift_id': giftId,
  'name': name,
  'image_url': imageUrl,
  'coins': coins,
  'status': 'pending',
  'expires_at': '2026-11-19T10:01:00+00:00',
  'expires_in_seconds': expiresInSeconds,
  'mine': mine,
};

Map<String, Object?> rtcJson([String token = 'tok1']) => {
  'app_id': 'agora-app',
  'channel': 'lvz_5_a1b2',
  'uid': 12,
  'token': token,
  // Far away: the bloc renews a token that is about to end.
  'expires_at': '2099-01-01T00:00:00+00:00',
};

Map<String, Object?> sessionBody(Map<String, Object?> call) => {
  'data': {'call': call, 'rtc': rtcJson()},
};

Map<String, Object?> callBody(Map<String, Object?> call) => {
  'data': {'call': call},
};

Map<String, Object?> billing(
  int secondsRemaining, {
  bool low = false,
  int? talk,
}) => {
  'balance': 500,
  'funded_until': null,
  'seconds_remaining': secondsRemaining,
  'low_balance': low,
  if (talk != null) 'talk_seconds_remaining': talk,
};

/// A call entity from [callJson]-style JSON.
CallRecord callRecord(Map<String, Object?> json) => CallModels.call(json);

final _en = appText;

/// The English message the app shows for an ended call, or null.
String? endMessageOf(ActiveCallState state) => state is ActiveCallEnded
    ? _en.callEndMessage(state.reason, state.call)
    : null;

/// One step of fake time: lets requests finish (Dio completes through
/// zero-length timers, which a bare `tester.pump()` does not run).
const tick = Duration(milliseconds: 1);

/// Coarse phase of a call state, as the old controller named it.
enum CallPhase { idle, starting, ringing, ongoing, ending, ended }

CallPhase phaseOf(ActiveCallState state) => switch (state) {
  ActiveCallStarting() => CallPhase.starting,
  ActiveCallRinging() => CallPhase.ringing,
  ActiveCallOngoing() => CallPhase.ongoing,
  ActiveCallEnding() => CallPhase.ending,
  ActiveCallEnded() => CallPhase.ended,
  ActiveCallIdle() ||
  ActiveCallPreparing() ||
  ActiveCallAwaitingConfirmation() ||
  ActiveCallStartFailed() => CallPhase.idle,
};

/// The real calls stack (repository, use cases, blocs) over a fake API, a
/// fake media engine and fake device services.
/// Stands in for the app-scoped `AppStatusBloc`: tests set its state.
class FakeAppStatusBloc extends Fake implements AppStatusBloc {
  final _controller = StreamController<AppStatusState>.broadcast(sync: true);
  AppStatusState _state = const AppStatusClear();

  @override
  AppStatusState get state => _state;

  @override
  Stream<AppStatusState> get stream => _controller.stream;

  void set(AppStatusState state) {
    _state = state;
    _controller.add(state);
  }

  @override
  bool get isClosed => _controller.isClosed;

  @override
  Future<void> close() => _controller.close();
}

class CallHarness {
  CallHarness({
    String role = 'boy',
    CallPermissionResult permission = CallPermissionResult.granted,
    GatedHttpAdapter? adapter,
    FakeRtc? rtcEngine,
    FakeBackgroundService? backgroundService,
    FakeOngoingCallControls? ongoingControls,
    Map<String, Object?>? config,
    DateTime Function()? now,
    int Function()? monotonicMs,
  }) : api = adapter ?? GatedHttpAdapter(),
       rtc = rtcEngine ?? FakeRtc(),
       background = backgroundService ?? FakeBackgroundService(),
       systemControls = ongoingControls ?? FakeOngoingCallControls(),
       permissions = FakePermissions(permission) {
    ApiSupport.configure(const AppEnv(apiBaseUrl: testApiBase));
    // A call with gift options loads the catalog at once.
    api.reply('GET', '/calls/gift-catalog', 200, giftCatalogBody());
    api.reply(
      'GET',
      '/calls/config',
      200,
      config ??
          {
            'data': {
              'enabled': true,
              'app_id': 'agora-app',
              'heartbeat_interval_seconds': 15,
            },
          },
    );
    hub = RealtimeHub(client: reverb, sessionSignals: _signals.stream);
    // The member's own channel, as in the app: `serverChanged` arrives on it
    // (call watchers ignore the shared members channel). The socket itself
    // stays "down" (tests opt in with `reverb.running`).
    unawaited(
      hub.start(userId: 1, role: role, membersChannel: false).then((_) {
        reverb
          ..running = false
          ..starts = 0;
      }),
    );
    repository = CallRepositoryImpl(
      remote: CallRemoteDataSource(testClient(api, tokens: tokens)),
      realtime: hub,
    )..updateSession(role);
    _activity = repository.watchActivity().listen(activity.add);
    bloc = ActiveCallBloc(
      getConfig: GetCallConfig(repository),
      startCall: StartCall(repository),
      acceptCall: AcceptCall(repository),
      getCall: GetCall(repository),
      cancelCall: CancelCall(repository),
      endCall: EndCall(repository),
      sendHeartbeat: SendCallHeartbeat(repository),
      renewToken: RenewCallToken(repository),
      watchChanges: WatchCallChanges(repository),
      reportActivity: ReportCallActivity(repository),
      requestPermissions: RequestCallPermissions(permissions),
      openPermissionSettings: OpenCallPermissionSettings(permissions),
      engineFactory: () => rtc,
      backgroundService: background,
      systemControls: systemControls,
      pictureInPicture: pip,
      ringback: ringback,
      getGiftCatalog: GetGiftCatalog(repository),
      sendGift: SendCallGift(repository),
      requestGift: RequestCallGift(repository),
      respondToGiftRequest: RespondToCallGiftRequest(repository),
      cancelGiftRequest: CancelCallGiftRequest(repository),
      newKey: giftKeys,
      now: now ?? DateTime.now,
      // Fake-async time, so the call timer follows `tester.pump`.
      monotonicMs: monotonicMs ?? () => clock.now().millisecondsSinceEpoch,
    )..add(const ActiveCallStarted());
    incoming = IncomingCallBloc(
      getIncomingCall: GetIncomingCall(repository),
      rejectCall: RejectCall(repository),
      watchChanges: WatchCallChanges(repository),
      reportActivity: ReportCallActivity(repository),
      getCall: GetCall(repository),
      systemUi: systemUi,
    )..add(const IncomingCallStarted());
  }

  /// Idempotency keys the bloc used for gifts, in order (`key-1`, `key-2`).
  final giftKeyLog = <String>[];
  String giftKeys() {
    final key = 'key-${giftKeyLog.length + 1}';
    giftKeyLog.add(key);
    return key;
  }

  final GatedHttpAdapter api;
  final FakeRtc rtc;
  final FakeBackgroundService background;
  final FakeOngoingCallControls systemControls;
  final pip = FakeCallPictureInPicture();
  late final pipBloc = CallPipBloc(pictureInPicture: pip);
  final keyguard = FakeCallKeyguard();
  final statusBloc = FakeAppStatusBloc();

  /// Flip to true: a maintenance or update block waits for the call to end.
  bool appBlockDeferred = false;
  late final dockBloc = CallDockBloc(
    keyguard: keyguard,
    appBlockDeferred: () => appBlockDeferred,
  );
  final ringback = FakeRingback();
  final FakePermissions permissions;
  final systemUi = FakeIncomingCallSystemUi();
  final tokens = MemoryTokenStore('test-token');
  final reverb = FakeReverbClient();
  final _signals = StreamController<SessionSignal>.broadcast();
  late final RealtimeHub hub;
  late final CallRepositoryImpl repository;
  late final ActiveCallBloc bloc;

  late final IncomingCallBloc incoming;
  final activity = <CallActivity>[];
  late final StreamSubscription<CallActivity> _activity;
  StreamSubscription<bool>? _coordination;

  ActiveCallState get state => bloc.state;
  CallPhase get phase => phaseOf(bloc.state);

  /// The last live state (ringing/ongoing/ending).
  ActiveCallLive get live => bloc.state as ActiveCallLive;

  /// A server-side `calls` change arriving over the socket.
  void serverChanged() => reverb.eventController.add(
    const ReverbEvent(
      channel: 'private-App.Models.User.1',
      event: 'member.page.updated',
      data: {
        'resources': ['calls'],
      },
    ),
  );

  /// Forwards the call's activity to the incoming bloc, as the app's
  /// `IncomingCallHost` does.
  void coordinate() {
    _coordination ??= bloc.stream
        .map((state) => state.isActive)
        .distinct()
        .listen(
          (inCall) => incoming.add(IncomingCallActiveCallChanged(inCall)),
        );
  }

  /// Places an outgoing call and confirms it.
  Future<void> placeCall(
    WidgetTester tester, {
    CallType type = CallType.video,
    CallTarget target = const CallTarget.random(),
  }) async {
    bloc.add(
      OutgoingCallRequested(StartCallRequest(type: type, target: target)),
    );
    await tester.pump(tick);
    bloc.add(const OutgoingCallConfirmed());
    await tester.pump(tick);
  }

  /// Brings the call to ongoing as the callee accepting.
  Future<void> acceptCall(WidgetTester tester, {String type = 'video'}) async {
    api.reply(
      'POST',
      '/calls/5/accept',
      200,
      sessionBody(
        callJson(status: 'ongoing', direction: 'incoming', type: type),
      ),
    );
    bloc.add(
      IncomingCallAcceptRequested(
        callRecord(callJson(direction: 'incoming', type: type)),
      ),
    );
    await tester.pump(tick);
  }

  /// Closes everything inside a widget test. In the widget-test fake zone a
  /// bloc's `close()` future does not complete, so the closes run side by
  /// side and are not awaited; every timer is cancelled synchronously.
  Future<void> close(WidgetTester tester) async {
    unawaited(_coordination?.cancel());
    unawaited(bloc.close());
    unawaited(incoming.close());
    unawaited(statusBloc.close());
    unawaited(_activity.cancel());
    unawaited(hub.dispose());
    unawaited(repository.dispose());
    unawaited(_signals.close());
    await tester.pump(tick);
  }

  Future<void> dispose() async {
    await _coordination?.cancel();
    await bloc.close();
    await incoming.close();
    await pipBloc.close();
    await dockBloc.close();
    await statusBloc.close();
    await pip.dispose();
    await _activity.cancel();
    await hub.dispose();
    await repository.dispose();
    await _signals.close();
  }
}

/// The call summary bloc over [repository].
CallSummaryBloc callSummaryBlocFor(
  CallRepositoryImpl repository, {
  List<Duration> pollDelays = const [],
}) => CallSummaryBloc(
  getCall: GetCall(repository),
  rateCall: RateCall(repository),
  skipRating: SkipCallRating(repository),
  pollDelays: pollDelays,
);

/// Use cases for a [CallsBloc] over [repository].
CallsBloc callsBlocFor(
  CallRepositoryImpl repository, {
  AppLifecycle? lifecycle,
  bool Function()? reopenPending,
}) => CallsBloc(
  lifecycle: lifecycle,
  reopenPending: reopenPending,
  getConfig: GetCallConfig(repository),
  getHistory: GetCallHistory(repository),
  hideCall: HideCall(repository),
  clearCallHistory: ClearCallHistory(repository),
  getMemberRole: GetCallMemberRole(repository),
  watchChanges: WatchCallChanges(repository),
  watchActivity: WatchCallActivity(repository),
);
