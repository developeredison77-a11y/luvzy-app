import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_config.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/services/call_device_services.dart';
import '../../../domain/services/rtc_engine.dart';
import '../../../domain/usecases/accept_call.dart';
import '../../../domain/usecases/cancel_call.dart';
import '../../../domain/usecases/end_call.dart';
import '../../../domain/usecases/get_call.dart';
import '../../../domain/usecases/get_call_config.dart';
import '../../../domain/usecases/open_call_permission_settings.dart';
import '../../../domain/usecases/renew_call_token.dart';
import '../../../domain/usecases/report_call_activity.dart';
import '../../../domain/usecases/request_call_permissions.dart';
import '../../../domain/usecases/send_call_heartbeat.dart';
import '../../../domain/usecases/start_call.dart';
import '../../../domain/usecases/watch_call_changes.dart';
import 'active_call_event.dart';
import 'active_call_state.dart';

/// Poll and clock cadence of a call (shorter in some tests).
class CallTimings {
  const CallTimings({
    this.ringPoll = const Duration(seconds: 2),
    this.tick = const Duration(seconds: 1),
  });

  final Duration ringPoll;
  final Duration tick;
}

enum _Phase { idle, starting, ringing, ongoing, ending, ended }

/// Owns the one live call: server state (ring polling, heartbeat, billing
/// reported by the server) and the media engine. App-scoped; the live call
/// screen only renders its state.
///
/// Money is server-authoritative: balance, low balance, paid seconds and
/// the end of an exhausted call all come from heartbeat/poll answers. The
/// local countdown only decides when to ask the server again.
class ActiveCallBloc extends Bloc<ActiveCallEvent, ActiveCallState> {
  ActiveCallBloc({
    required GetCallConfig getConfig,
    required StartCall startCall,
    required AcceptCall acceptCall,
    required GetCall getCall,
    required CancelCall cancelCall,
    required EndCall endCall,
    required SendCallHeartbeat sendHeartbeat,
    required RenewCallToken renewToken,
    required WatchCallChanges watchChanges,
    required ReportCallActivity reportActivity,
    required RequestCallPermissions requestPermissions,
    required OpenCallPermissionSettings openPermissionSettings,
    required RtcEngineGatewayFactory engineFactory,
    required CallBackgroundService backgroundService,
    CallTimings timings = const CallTimings(),
  }) : _getConfig = getConfig,
       _startCall = startCall,
       _acceptCall = acceptCall,
       _getCall = getCall,
       _cancelCall = cancelCall,
       _endCall = endCall,
       _sendHeartbeat = sendHeartbeat,
       _renewCallToken = renewToken,
       _watchChanges = watchChanges,
       _reportActivity = reportActivity,
       _requestPermissions = requestPermissions,
       _openPermissionSettings = openPermissionSettings,
       _engineFactory = engineFactory,
       _background = backgroundService,
       _timings = timings,
       super(const ActiveCallIdle()) {
    on<ActiveCallStarted>(_onStarted);
    on<OutgoingCallRequested>(_onOutgoingRequested);
    on<OutgoingCallConfirmed>(_onOutgoingConfirmed);
    on<OutgoingCallDismissed>(_onOutgoingDismissed);
    on<IncomingCallAcceptRequested>(_onAcceptRequested);
    on<ActiveCallHangUpRequested>(_onHangUp);
    on<ActiveCallMuteToggled>(_onMuteToggled);
    on<ActiveCallSpeakerToggled>(_onSpeakerToggled);
    on<ActiveCallCameraToggled>(_onCameraToggled);
    on<ActiveCallCameraSwitched>(_onCameraSwitched);
    on<ActiveCallReset>(_onReset);
    on<ActiveCallPermissionSettingsRequested>(_onOpenSettings);
    on<ActiveCallRingPollDue>(_onRingPollDue);
    on<ActiveCallTicked>(_onTicked);
    on<ActiveCallHeartbeatDue>(_onHeartbeatDue);
    on<ActiveCallBalanceRefreshRequested>(_onBalanceRefreshRequested);
    on<ActiveCallExhaustionDue>(_onExhaustionDue);
    on<ActiveCallPeerGraceExpired>(_onPeerGraceExpired);
    on<ActiveCallTokenRenewalDue>(_onTokenRenewalDue);
    on<ActiveCallRtcEventReceived>(_onRtcEvent);
    on<ActiveCallServerChanged>(_onServerChanged);
  }

  final GetCallConfig _getConfig;
  final StartCall _startCall;
  final AcceptCall _acceptCall;
  final GetCall _getCall;
  final CancelCall _cancelCall;
  final EndCall _endCall;
  final SendCallHeartbeat _sendHeartbeat;
  final RenewCallToken _renewCallToken;
  final WatchCallChanges _watchChanges;
  final ReportCallActivity _reportActivity;
  final RequestCallPermissions _requestPermissions;
  final OpenCallPermissionSettings _openPermissionSettings;
  final RtcEngineGatewayFactory _engineFactory;
  final CallBackgroundService _background;
  final CallTimings _timings;

  /// Minimum gap between two exhaustion heartbeats.
  static const _exhaustionGap = Duration(seconds: 1);

  /// How long a dropped peer gets to come back before the server is asked.
  static const _peerGrace = Duration(seconds: 20);

  /// Waits between token renewal retries (one retry per entry).
  static const _renewBackoff = [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 10),
  ];

  // ---- The call (the state is built from these) ----
  _Phase _phase = _Phase.idle;
  CallRecord? _call;
  RtcCredentials? _rtc;
  bool _video = true;
  bool _muted = false;
  bool _cameraOff = false;
  bool _speakerOn = false;
  int? _remoteUid;
  bool _reconnecting = false;
  int _elapsed = 0;
  bool _lowBalance = false;
  int? _secondsRemaining;
  int? _balance;
  int? _talk;
  CallTimeWarning _warning = CallTimeWarning.none;
  CallTimeWarning _alertedStage = CallTimeWarning.none;
  int _alertSeq = 0;
  int _engineRevision = 0;

  // ---- Machinery ----
  StartCallRequest? _pending;
  RtcEngineGateway? _engine;
  StreamSubscription<RtcEvent>? _engineEvents;
  StreamSubscription<void>? _serverChanges;
  Timer? _ringTimer;
  Timer? _heartbeatTimer;
  Timer? _tickTimer;
  Timer? _peerGraceTimer;
  Timer? _renewRetryTimer;
  bool _backgroundRunning = false;
  bool _busy = false;
  bool _ending = false;
  bool _concluding = false;
  bool _renewActive = false;
  bool _serverCheck = false;

  // Our own link and the peer's presence are tracked apart; `reconnecting`
  // is their union.
  bool _ownReconnecting = false;
  bool _peerReconnecting = false;
  int? _droppedPeerUid;

  // Running for 1 s after an exhaustion heartbeat so they cannot come in a
  // burst.
  Timer? _exhaustionCooldown;

  // Fires at the exact end of the paid time of a low-balance call.
  Timer? _exhaustionTimer;

  // A wallet-return refresh waiting for the cooldown to end.
  Timer? _refreshTimer;

  /// The media engine of the running call, for its video views.
  RtcEngineGateway? get engine => _engine;

  bool get _active =>
      _phase == _Phase.starting ||
      _phase == _Phase.ringing ||
      _phase == _Phase.ongoing ||
      _phase == _Phase.ending;

  void _dispatch(ActiveCallEvent event) {
    if (!isClosed) add(event);
  }

  // ---- Start ----

  void _onStarted(ActiveCallStarted event, Emitter<ActiveCallState> emit) {
    _serverChanges ??= _watchChanges().listen(
      (_) => _dispatch(const ActiveCallServerChanged()),
    );
  }

  Future<void> _onOutgoingRequested(
    OutgoingCallRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    // The start flow tells the member they are already on a call.
    if (_active || _busy) return;
    _busy = true;
    final request = event.request;
    _pending = request;
    emit(ActiveCallPreparing(request));
    CallConfig config;
    try {
      config = await _getConfig();
    } on Object {
      config = const CallConfig(enabled: false);
    }
    if (isClosed || !identical(_pending, request)) return;
    if (!config.enabled) {
      _abandon(request);
      emit(
        ActiveCallStartFailed(
          reason: CallStartFailureReason.unavailable,
          video: request.isVideo,
        ),
      );
      return;
    }
    final rate = request.rate;
    final balance = request.balance;
    if (!request.free && rate != null && balance != null && balance < rate) {
      _abandon(request);
      emit(
        ActiveCallStartFailed(
          reason: CallStartFailureReason.insufficientCoins,
          video: request.isVideo,
          requiredCoins: rate,
          balance: balance,
        ),
      );
      return;
    }
    emit(ActiveCallAwaitingConfirmation(request));
  }

  void _abandon(StartCallRequest request) {
    if (identical(_pending, request)) _pending = null;
    _busy = false;
  }

  void _onOutgoingDismissed(
    OutgoingCallDismissed event,
    Emitter<ActiveCallState> emit,
  ) {
    final request = _pending;
    if (request == null || state is! ActiveCallAwaitingConfirmation) return;
    _abandon(request);
    emit(const ActiveCallIdle());
  }

  Future<void> _onOutgoingConfirmed(
    OutgoingCallConfirmed event,
    Emitter<ActiveCallState> emit,
  ) async {
    final request = _pending;
    if (request == null || state is! ActiveCallAwaitingConfirmation) return;
    _pending = null;
    try {
      await _placeOutgoing(request, emit);
    } finally {
      _busy = false;
    }
  }

  Future<void> _placeOutgoing(
    StartCallRequest request,
    Emitter<ActiveCallState> emit,
  ) async {
    final video = request.isVideo;
    if (!await _permissionsGranted(video, emit)) return;
    _resetCall(video: video);
    _phase = _Phase.starting;
    emit(ActiveCallStarting(video: video, speakerOn: _speakerOn));
    final CallSession session;
    try {
      session = await _startCall(type: request.type, target: request.target);
    } on Failure catch (failure) {
      if (_phase == _Phase.starting) _phase = _Phase.idle;
      emit(
        _startFailed(
          failure,
          video: video,
          fallbackCoins: request.rate,
          fallbackBalance: request.balance,
        ),
      );
      return;
    }
    if (isClosed) return;
    if (_phase != _Phase.starting) {
      // Hung up while the call was being created: withdraw it.
      await _quietly(() => _cancelCall(session.call.id));
      return;
    }
    _reportBalance(session.call.billing?.balance);
    _call = session.call;
    _rtc = session.rtc;
    _balance = session.call.billing?.balance;
    _cameraOff = false;
    _speakerOn = session.call.isVideo;
    _phase = _Phase.ringing;
    emit(_live());
    await _joinChannel(session, emit);
    if (_phase == _Phase.ringing) _startRingPolling();
  }

  Future<void> _onAcceptRequested(
    IncomingCallAcceptRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_active || _busy) return;
    _busy = true;
    final incoming = event.call;
    final video = incoming.isVideo;
    try {
      if (!await _permissionsGranted(
        video,
        emit,
        incomingCallId: incoming.id,
      )) {
        return;
      }
      _resetCall(video: video);
      _phase = _Phase.starting;
      emit(ActiveCallStarting(video: video, speakerOn: _speakerOn));
      final CallSession session;
      try {
        session = await _acceptCall(incoming.id);
      } on Failure catch (failure) {
        if (_phase == _Phase.starting) _phase = _Phase.idle;
        emit(_startFailed(failure, video: video, incomingCallId: incoming.id));
        return;
      }
      if (isClosed) return;
      if (_phase != _Phase.starting) {
        // Hung up while the call was being accepted: end it.
        await _quietly(() => _endCall(session.call.id));
        return;
      }
      _call = session.call;
      _rtc = session.rtc;
      _balance = session.call.billing?.balance;
      _elapsed = session.call.durationSeconds;
      _speakerOn = session.call.isVideo;
      _phase = _Phase.ongoing;
      emit(_live());
      await _joinChannel(session, emit);
      if (_phase == _Phase.ongoing) _startOngoingTimers();
    } finally {
      _busy = false;
    }
  }

  Future<bool> _permissionsGranted(
    bool video,
    Emitter<ActiveCallState> emit, {
    int? incomingCallId,
  }) async {
    final result = await _requestPermissions(video: video);
    if (result == CallPermissionResult.granted) return true;
    if (isClosed) return false;
    _phase = _Phase.idle;
    emit(
      ActiveCallStartFailed(
        reason: result == CallPermissionResult.permanentlyDenied
            ? CallStartFailureReason.permissionBlocked
            : CallStartFailureReason.permissionDenied,
        video: video,
        incomingCallId: incomingCallId,
      ),
    );
    return false;
  }

  ActiveCallStartFailed _startFailed(
    Failure failure, {
    required bool video,
    int? fallbackCoins,
    int? fallbackBalance,
    int? incomingCallId,
  }) {
    if (failure.statusCode == 422 && failure.requiredCoins != null) {
      return ActiveCallStartFailed(
        reason: CallStartFailureReason.insufficientCoins,
        video: video,
        failure: failure,
        requiredCoins: failure.requiredCoins ?? fallbackCoins,
        balance: failure.balance ?? fallbackBalance,
        incomingCallId: incomingCallId,
      );
    }
    return ActiveCallStartFailed(
      reason: switch (failure.statusCode) {
        503 => CallStartFailureReason.unavailable,
        409 => CallStartFailureReason.busy,
        403 => CallStartFailureReason.rejected,
        _ => CallStartFailureReason.other,
      },
      video: video,
      failure: failure,
      incomingCallId: incomingCallId,
    );
  }

  Future<void> _joinChannel(
    CallSession session,
    Emitter<ActiveCallState> emit,
  ) async {
    final engine = _engineFactory();
    _engine = engine;
    _engineEvents = engine.events.listen(
      (event) => _dispatch(ActiveCallRtcEventReceived(event)),
    );
    await _startBackground(video: session.call.isVideo);
    try {
      await engine.join(
        appId: session.rtc.appId,
        token: session.rtc.token,
        channel: session.rtc.channel,
        uid: session.rtc.uid,
        video: session.call.isVideo,
      );
    } catch (error) {
      debugPrint('Agora join failed: $error');
      await _finish(
        emit,
        reason: CallEndReason.connectFailed,
        notifyServer: true,
      );
    }
  }

  // ---- Ringing ----

  void _startRingPolling() {
    _ringTimer?.cancel();
    _ringTimer = Timer.periodic(
      _timings.ringPoll,
      (_) => _dispatch(const ActiveCallRingPollDue()),
    );
  }

  Future<void> _onRingPollDue(
    ActiveCallRingPollDue event,
    Emitter<ActiveCallState> emit,
  ) => _pollRinging(emit);

  Future<void> _pollRinging(Emitter<ActiveCallState> emit) async {
    final call = _call;
    if (call == null || _phase != _Phase.ringing || _ending) return;
    try {
      final latest = await _getCall(call.id);
      if (isClosed || _phase != _Phase.ringing || _call?.id != call.id) {
        return;
      }
      await _applyServerCall(latest, emit);
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
      }
    }
  }

  /// Shared by ring polling and heartbeats.
  Future<void> _applyServerCall(
    CallRecord latest,
    Emitter<ActiveCallState> emit,
  ) async {
    if (latest.status.isTerminal) {
      await _finish(emit, reason: _endReason(latest), notifyServer: false);
      return;
    }
    final billing = latest.billing;
    _reportBalance(billing?.balance);
    final wasRinging = _phase == _Phase.ringing;
    final ongoing = latest.status == CallStatus.ongoing;
    _call = latest;
    if (ongoing) {
      _phase = _Phase.ongoing;
      if (wasRinging) _elapsed = latest.durationSeconds;
    }
    if (billing != null) _balance = billing.balance;
    _lowBalance = billing?.lowBalance ?? false;
    _secondsRemaining = billing?.secondsRemaining;
    _talk = ongoing && !latest.isIncoming && latest.isBillable
        ? billing?.talkSecondsRemaining
        : null;
    _updateWarning();
    emit(_live());
    if (wasRinging && ongoing) {
      _ringTimer?.cancel();
      _startOngoingTimers();
    }
    _armExhaustionTimer(latest);
  }

  /// Schedules the server check for the exact moment the paid time of a call
  /// whose balance cannot pay the next minute runs out (the server rounds
  /// `seconds_remaining` up, so this is never early); the per-second tick is
  /// the fallback.
  void _armExhaustionTimer(CallRecord latest) {
    _exhaustionTimer?.cancel();
    _exhaustionTimer = null;
    final billing = latest.billing;
    final seconds =
        _talk ??
        (billing?.lowBalance ?? false ? billing?.secondsRemaining : null);
    if (latest.status != CallStatus.ongoing ||
        latest.isIncoming ||
        !latest.isBillable ||
        billing == null ||
        seconds == null) {
      return;
    }
    final callId = latest.id;
    _exhaustionTimer = Timer(
      seconds > 0 ? Duration(seconds: seconds) : _exhaustionGap,
      () => _dispatch(ActiveCallExhaustionDue(callId)),
    );
  }

  void _onExhaustionDue(
    ActiveCallExhaustionDue event,
    Emitter<ActiveCallState> emit,
  ) {
    if (_call?.id == event.callId) _checkExhausted();
  }

  // ---- Running ----

  void _startOngoingTimers() {
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      _timings.tick,
      (_) => _dispatch(const ActiveCallTicked()),
    );
    unawaited(_scheduleHeartbeat());
  }

  Future<void> _scheduleHeartbeat() async {
    var seconds = 15;
    try {
      seconds = (await _getConfig()).heartbeatIntervalSeconds;
    } on Object {
      // Fall back to the documented default cadence.
    }
    if (isClosed || _phase != _Phase.ongoing) return;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(
      Duration(seconds: seconds < 1 ? 15 : seconds),
      (_) => _dispatch(const ActiveCallHeartbeatDue()),
    );
  }

  void _onTicked(ActiveCallTicked event, Emitter<ActiveCallState> emit) {
    if (_phase != _Phase.ongoing) return;
    final remaining = _secondsRemaining;
    final next = remaining == null ? null : (remaining > 0 ? remaining - 1 : 0);
    _elapsed++;
    _secondsRemaining = next;
    final talk = _talk;
    if (talk != null) _talk = talk > 0 ? talk - 1 : 0;
    _updateWarning();
    emit(_live());
    // `next == 0` with a low balance also counts when the server reported
    // talk time: coins spent elsewhere mid-call make that figure stale.
    if (_talk == 0 || (next == 0 && _lowBalance)) _checkExhausted();
  }

  /// Moves the warning stage with the remaining talk time. A more severe
  /// stage raises the alert counter once; a milder one (after a top-up) only
  /// lowers the remembered stage so dropping again alerts again.
  void _updateWarning() {
    final talk = _talk;
    final stage = talk == null
        ? CallTimeWarning.none
        : talk <= 30
        ? CallTimeWarning.thirtySeconds
        : talk <= 60
        ? CallTimeWarning.oneMinute
        : talk <= 120
        ? CallTimeWarning.twoMinutes
        : CallTimeWarning.none;
    _warning = stage;
    if (stage.index > _alertedStage.index) {
      _alertedStage = stage;
      _alertSeq++;
    } else if (stage.index < _alertedStage.index &&
        talk != null &&
        talk > _stageLimit(_alertedStage) + _warningHysteresis) {
      // Only a clear rise (a top-up) re-arms; heartbeat jitter of a second
      // or two around a threshold must not alert twice.
      _alertedStage = stage;
    }
  }

  /// Largest talk time (seconds) that still belongs to [stage].
  static int _stageLimit(CallTimeWarning stage) => switch (stage) {
    CallTimeWarning.thirtySeconds => 30,
    CallTimeWarning.oneMinute => 60,
    CallTimeWarning.twoMinutes => 120,
    CallTimeWarning.none => 0,
  };

  /// How far above a stage limit the talk time must rise to re-arm it.
  static const _warningHysteresis = 5;

  void _onBalanceRefreshRequested(
    ActiveCallBalanceRefreshRequested event,
    Emitter<ActiveCallState> emit,
  ) {
    final call = _call;
    if (_phase != _Phase.ongoing ||
        _ending ||
        call == null ||
        !call.isBillable ||
        call.isIncoming) {
      return;
    }
    if (_exhaustionCooldown?.isActive ?? false) {
      // Too soon after the last beat: ask again once the cooldown is over so
      // the return from the wallet is never left with a stale countdown.
      _refreshTimer ??= Timer(_exhaustionGap, () {
        _refreshTimer = null;
        _dispatch(const ActiveCallBalanceRefreshRequested());
      });
      return;
    }
    _exhaustionCooldown = Timer(_exhaustionGap, () {});
    _dispatch(const ActiveCallHeartbeatDue());
  }

  /// The paid horizon ran out while the balance is low: nothing more is
  /// funded, so ask the server now (at most once a second) instead of
  /// waiting for the next periodic heartbeat; it ends the call at once.
  /// `secondsRemaining` also reaches 0 at every minute boundary of a
  /// well-funded call, hence the low-balance condition. When the server
  /// reports the whole talk time, only that reaching 0 counts.
  void _checkExhausted() {
    final call = _call;
    if (_phase != _Phase.ongoing ||
        !(_talk == 0 ||
            (_lowBalance && (_talk == null || _secondsRemaining == 0))) ||
        (_exhaustionCooldown?.isActive ?? false) ||
        call == null ||
        !call.isBillable ||
        call.isIncoming) {
      return;
    }
    _exhaustionCooldown = Timer(_exhaustionGap, () {});
    _dispatch(const ActiveCallHeartbeatDue());
  }

  Future<void> _onHeartbeatDue(
    ActiveCallHeartbeatDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (call == null || _phase != _Phase.ongoing || _ending) return;
    try {
      final latest = await _sendHeartbeat(call.id);
      if (isClosed || _phase != _Phase.ongoing || _call?.id != call.id) {
        return;
      }
      await _applyServerCall(latest, emit);
    } on Failure catch (failure) {
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
      }
      // Other failures: the next heartbeat retries; the server ends the call
      // itself if heartbeats stay missing.
    }
  }

  Future<void> _onServerChanged(
    ActiveCallServerChanged event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    if (call == null || _ending) return;
    if (_phase == _Phase.ringing) {
      await _pollRinging(emit);
      return;
    }
    if (_phase != _Phase.ongoing || _serverCheck) return;
    // Only an end is taken from here; billing comes from heartbeats.
    _serverCheck = true;
    try {
      final latest = await _getCall(call.id);
      if (isClosed || _phase != _Phase.ongoing || _call?.id != call.id) return;
      if (latest.status.isTerminal) {
        await _finish(emit, reason: _endReason(latest), notifyServer: false);
      }
    } on Failure {
      // Heartbeats keep checking.
    } finally {
      _serverCheck = false;
    }
  }

  // ---- Media engine ----

  Future<void> _onRtcEvent(
    ActiveCallRtcEventReceived event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_ending || !_active) return;
    switch (event.event) {
      case RtcJoined():
        // Video views become available once joined; rebuild to show them.
        _engineRevision++;
        _emitCurrent(emit);
      case RtcRemoteJoined(:final uid):
        if (uid == _droppedPeerUid) _clearPeerDrop();
        _remoteUid = uid;
        _emitCurrent(emit);
        _syncReconnecting(emit);
      case RtcRemoteOffline(:final uid, :final dropped):
        _remoteUid = null;
        _emitCurrent(emit);
        if (_phase != _Phase.ongoing) return;
        if (dropped) {
          // Connection loss, not a hang-up: give the peer time to come back.
          _startPeerGrace(uid, emit);
        } else {
          // The peer left, or the server ended the call and banned the
          // channel: the server tells which, and decides the reason.
          await _concludeFromServer(
            emit,
            fallback: CallEndReason.peerLeft,
            fallbackServerReason: 'hangup',
          );
        }
      case final RtcLinkChanged change:
        await _onLinkChanged(change, emit);
      case RtcTokenWillExpire() || RtcTokenExpired():
        await _renewToken(emit);
      case RtcFailure(:final code):
        debugPrint('Agora error: $code');
    }
  }

  Future<void> _onLinkChanged(
    RtcLinkChanged event,
    Emitter<ActiveCallState> emit,
  ) async {
    switch (event.state) {
      case RtcLinkState.reconnecting:
        _ownReconnecting = true;
        _syncReconnecting(emit);
      case RtcLinkState.connected:
        _ownReconnecting = false;
        _syncReconnecting(emit);
      case RtcLinkState.failed:
        await _concludeFromServer(emit);
      case RtcLinkState.disconnected:
        switch (event.reason) {
          case RtcLinkReason.bannedByServer ||
              RtcLinkReason.invalidToken ||
              RtcLinkReason.tokenExpired ||
              RtcLinkReason.rejectedByServer:
            await _concludeFromServer(emit);
          case RtcLinkReason.leftChannel ||
              RtcLinkReason.lost ||
              RtcLinkReason.other:
            break;
        }
      case RtcLinkState.connecting:
        break;
    }
  }

  void _syncReconnecting(Emitter<ActiveCallState> emit) {
    final value = _ownReconnecting || _peerReconnecting;
    if (value != _reconnecting) {
      _reconnecting = value;
      _emitCurrent(emit);
    }
  }

  void _startPeerGrace(int uid, Emitter<ActiveCallState> emit) {
    _droppedPeerUid = uid;
    _peerReconnecting = true;
    _syncReconnecting(emit);
    _peerGraceTimer ??= Timer(_peerGrace, () {
      _peerGraceTimer = null;
      _dispatch(const ActiveCallPeerGraceExpired());
    });
  }

  Future<void> _onPeerGraceExpired(
    ActiveCallPeerGraceExpired event,
    Emitter<ActiveCallState> emit,
  ) => _concludeFromServer(emit);

  void _clearPeerDrop() {
    _peerGraceTimer?.cancel();
    _peerGraceTimer = null;
    _droppedPeerUid = null;
    _peerReconnecting = false;
  }

  /// The connection to the other side is gone or the engine was kicked out.
  /// The server decides what that means: when it already ended the call (the
  /// other side hung up, coins ran out, account suspended) its reason is
  /// shown and nothing is sent; otherwise (or when it cannot be asked) the
  /// call is ended here with [fallback], a lost connection by default.
  Future<void> _concludeFromServer(
    Emitter<ActiveCallState> emit, {
    CallEndReason fallback = CallEndReason.connectionLost,
    String fallbackServerReason = 'connection_lost',
  }) async {
    if (_ending || _concluding || isClosed) return;
    _concluding = true;
    try {
      final call = _call;
      CallRecord? latest;
      if (call != null) {
        try {
          latest = await _getCall(call.id);
        } on Object {
          // Unreachable server: treat the connection as lost below.
        }
      }
      // A local hang-up or another conclusion may have won while waiting.
      if (_ending || isClosed || _call?.id != call?.id) return;
      if (latest != null && latest.status.isTerminal) {
        await _finish(emit, reason: _endReason(latest), notifyServer: false);
      } else {
        await _finish(
          emit,
          reason: fallback,
          notifyServer: true,
          serverReason: fallbackServerReason,
        );
      }
    } finally {
      _concluding = false;
    }
  }

  Future<void> _onTokenRenewalDue(
    ActiveCallTokenRenewalDue event,
    Emitter<ActiveCallState> emit,
  ) => _renewToken(emit, event.attempt);

  /// Fetches a fresh token and hands it to the engine. Network and 5xx
  /// failures are retried with a backoff; a call the server no longer knows
  /// or allows (404/409/403) is concluded through the server check.
  Future<void> _renewToken(
    Emitter<ActiveCallState> emit, [
    int attempt = 0,
  ]) async {
    if (attempt == 0) {
      if (_renewActive) return;
      _renewActive = true;
    }
    final call = _call;
    final engine = _engine;
    if (call == null || engine == null || _ending || isClosed) {
      _renewActive = false;
      return;
    }
    bool stillCurrent() =>
        !isClosed && !_ending && _engine == engine && _call?.id == call.id;
    try {
      final rtc = await _renewCallToken(call.id);
      if (stillCurrent()) await engine.renewToken(rtc.token);
      _renewActive = false;
      return;
    } catch (error) {
      if (!stillCurrent()) {
        _renewActive = false;
        return;
      }
      final status = error is Failure ? error.statusCode : null;
      if (status == 404 || status == 409 || status == 403) {
        _renewActive = false;
        await _concludeFromServer(emit);
        return;
      }
      final retryable =
          error is! Failure || status == null || status >= 500 || status == 429;
      if (!retryable || attempt >= _renewBackoff.length) {
        // A later onTokenPrivilegeWillExpire / onRequestToken tries again.
        _renewActive = false;
        return;
      }
      _renewRetryTimer = Timer(_renewBackoff[attempt], () {
        _renewRetryTimer = null;
        _dispatch(ActiveCallTokenRenewalDue(attempt + 1));
      });
    }
  }

  // ---- Controls ----

  Future<void> _onMuteToggled(
    ActiveCallMuteToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active) return;
    _muted = !_muted;
    _emitCurrent(emit);
    await _engine?.setMuted(_muted);
  }

  Future<void> _onSpeakerToggled(
    ActiveCallSpeakerToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active) return;
    _speakerOn = !_speakerOn;
    _emitCurrent(emit);
    await _engine?.setSpeakerphone(_speakerOn);
  }

  Future<void> _onCameraToggled(
    ActiveCallCameraToggled event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active) return;
    _cameraOff = !_cameraOff;
    _emitCurrent(emit);
    await _engine?.setCameraOff(_cameraOff);
  }

  Future<void> _onCameraSwitched(
    ActiveCallCameraSwitched event,
    Emitter<ActiveCallState> emit,
  ) async => _engine?.switchCamera();

  Future<void> _onHangUp(
    ActiveCallHangUpRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (!_active || _ending) return;
    await _finish(emit, notifyServer: true);
  }

  Future<void> _onOpenSettings(
    ActiveCallPermissionSettingsRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    try {
      await _openPermissionSettings();
    } on Object catch (error) {
      debugPrint('Opening the app settings failed: $error');
    }
  }

  void _onReset(ActiveCallReset event, Emitter<ActiveCallState> emit) {
    if (_phase == _Phase.ended || state is ActiveCallStartFailed) {
      _phase = _Phase.idle;
      emit(const ActiveCallIdle());
    }
  }

  // ---- End ----

  /// Cancels or ends the call on the server (when [notifyServer]), then tears
  /// everything down. [serverReason] is sent with an end.
  Future<void> _finish(
    Emitter<ActiveCallState> emit, {
    CallEndReason? reason,
    required bool notifyServer,
    String serverReason = 'hangup',
  }) async {
    if (_ending || isClosed) return;
    _ending = true;
    final call = _call;
    final phaseBefore = _phase;
    _phase = _Phase.ending;
    emit(_live());
    _cancelTimers();
    _ownReconnecting = _peerReconnecting = false;
    _droppedPeerUid = null;
    if (notifyServer && call != null) {
      // The server also ends calls by itself (timeout / stale heartbeat).
      await _quietly(
        () => phaseBefore == _Phase.ringing && !call.isIncoming
            ? _cancelCall(call.id)
            : _endCall(call.id, reason: serverReason),
      );
    }
    await _releaseEngine();
    if (isClosed) return;
    _reportActivity(const CallFinished());
    _ending = false;
    _phase = _Phase.ended;
    emit(ActiveCallEnded(call: _call, reason: reason));
  }

  Future<void> _quietly(Future<Object?> Function() request) async {
    try {
      await request();
    } on Failure {
      // Nothing to show: the server settles the call on its own.
    }
  }

  Future<void> _releaseEngine() async {
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) {
      await engine.leave();
      await engine.release();
    }
    _stopBackground();
  }

  Future<void> _startBackground({required bool video}) async {
    _backgroundRunning = true;
    try {
      await _background.start(video: video);
    } catch (error) {
      debugPrint('Call background service failed to start: $error');
    }
  }

  void _stopBackground() {
    if (!_backgroundRunning) return;
    _backgroundRunning = false;
    unawaited(
      Future<void>.sync(_background.stop).catchError((Object error) {
        debugPrint('Call background service failed to stop: $error');
      }),
    );
  }

  // ---- State ----

  void _resetCall({required bool video}) {
    _call = null;
    _rtc = null;
    _video = video;
    _muted = false;
    _cameraOff = false;
    _speakerOn = video;
    _remoteUid = null;
    _reconnecting = false;
    _elapsed = 0;
    _lowBalance = false;
    _secondsRemaining = null;
    _balance = null;
    _talk = null;
    _warning = CallTimeWarning.none;
    _alertedStage = CallTimeWarning.none;
    _alertSeq = 0;
    _engineRevision = 0;
    _ownReconnecting = false;
    _peerReconnecting = false;
    _droppedPeerUid = null;
  }

  void _emitCurrent(Emitter<ActiveCallState> emit) {
    switch (_phase) {
      case _Phase.starting:
        emit(ActiveCallStarting(video: _video, speakerOn: _speakerOn));
      case _Phase.ringing || _Phase.ongoing || _Phase.ending:
        emit(_live());
      case _Phase.idle || _Phase.ended:
        break;
    }
  }

  ActiveCallLive _live() {
    final call = _call;
    if (_phase == _Phase.ringing && call != null) {
      return ActiveCallRinging(
        call: call,
        rtc: _rtc,
        muted: _muted,
        cameraOff: _cameraOff,
        speakerOn: _speakerOn,
        remoteUid: _remoteUid,
        reconnecting: _reconnecting,
        elapsedSeconds: _elapsed,
        lowBalance: _lowBalance,
        secondsRemaining: _secondsRemaining,
        balance: _balance,
        engineRevision: _engineRevision,
        talkSecondsRemaining: _talk,
        timeWarning: _warning,
        timeWarningAlert: _alertSeq,
      );
    }
    if (_phase == _Phase.ongoing && call != null) {
      return ActiveCallOngoing(
        call: call,
        rtc: _rtc,
        muted: _muted,
        cameraOff: _cameraOff,
        speakerOn: _speakerOn,
        remoteUid: _remoteUid,
        reconnecting: _reconnecting,
        elapsedSeconds: _elapsed,
        lowBalance: _lowBalance,
        secondsRemaining: _secondsRemaining,
        balance: _balance,
        engineRevision: _engineRevision,
        talkSecondsRemaining: _talk,
        timeWarning: _warning,
        timeWarningAlert: _alertSeq,
      );
    }
    return ActiveCallEnding(
      call: call,
      rtc: _rtc,
      muted: _muted,
      cameraOff: _cameraOff,
      speakerOn: _speakerOn,
      remoteUid: _remoteUid,
      reconnecting: _reconnecting,
      elapsedSeconds: _elapsed,
      lowBalance: _lowBalance,
      secondsRemaining: _secondsRemaining,
      balance: _balance,
      engineRevision: _engineRevision,
      talkSecondsRemaining: _talk,
      timeWarning: _warning,
      timeWarningAlert: _alertSeq,
    );
  }

  void _reportBalance(int? balance) {
    if (balance != null) _reportActivity(CallBalanceReported(balance));
  }

  static CallEndReason _endReason(CallRecord call) => switch (call.endReason) {
    'insufficient_balance' =>
      call.isIncoming ? CallEndReason.callEnded : CallEndReason.balanceRanOut,
    'connection_lost' => CallEndReason.connectionLost,
    'timeout' => CallEndReason.noAnswer,
    'rejected' => CallEndReason.declined,
    'cancelled' => CallEndReason.cancelled,
    'blocked' || 'ineligible' => CallEndReason.notConnected,
    _ => switch (call.status) {
      CallStatus.missed => CallEndReason.noAnswer,
      CallStatus.rejected => CallEndReason.declined,
      CallStatus.cancelled => CallEndReason.cancelled,
      CallStatus.failed => CallEndReason.failed,
      _ => CallEndReason.generic,
    },
  };

  void _cancelTimers() {
    _ringTimer?.cancel();
    _heartbeatTimer?.cancel();
    _tickTimer?.cancel();
    _peerGraceTimer?.cancel();
    _renewRetryTimer?.cancel();
    _exhaustionCooldown?.cancel();
    _exhaustionTimer?.cancel();
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _ringTimer = _heartbeatTimer = _tickTimer = null;
    _peerGraceTimer = _renewRetryTimer = _exhaustionCooldown = null;
    _exhaustionTimer = null;
    _renewActive = false;
  }

  @override
  Future<void> close() async {
    // Torn down at once, as the old controller's dispose did; nothing here
    // waits on the media engine or the platform.
    _cancelTimers();
    unawaited(_engineEvents?.cancel());
    _engineEvents = null;
    unawaited(_serverChanges?.cancel());
    _serverChanges = null;
    final engine = _engine;
    _engine = null;
    if (engine != null) unawaited(engine.release());
    _stopBackground();
    return super.close();
  }
}
