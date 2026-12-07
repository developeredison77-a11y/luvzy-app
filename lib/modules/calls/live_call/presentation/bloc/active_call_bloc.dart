import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/errors/failure.dart';
import '../../../../../core/utils/uuid.dart';
import '../../../domain/entities/call_activity.dart';
import '../../../domain/entities/call_config.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/services/call_device_services.dart';
import '../../../domain/services/rtc_engine.dart';
import '../../../domain/usecases/accept_call.dart';
import '../../../domain/usecases/cancel_call.dart';
import '../../../domain/usecases/cancel_call_gift_request.dart';
import '../../../domain/usecases/end_call.dart';
import '../../../domain/usecases/get_call.dart';
import '../../../domain/usecases/get_call_config.dart';
import '../../../domain/usecases/open_call_permission_settings.dart';
import '../../../domain/usecases/renew_call_token.dart';
import '../../../domain/usecases/request_call_gift.dart';
import '../../../domain/usecases/respond_to_call_gift_request.dart';
import '../../../domain/usecases/report_call_activity.dart';
import '../../../domain/usecases/request_call_permissions.dart';
import '../../../domain/usecases/send_call_gift.dart';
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
    required SendCallGift sendGift,
    required RequestCallGift requestGift,
    required RespondToCallGiftRequest respondToGiftRequest,
    required CancelCallGiftRequest cancelGiftRequest,
    CallTimings timings = const CallTimings(),
    String Function() newKey = uuidV4,
    DateTime Function() now = DateTime.now,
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
       _sendGift = sendGift,
       _requestGift = requestGift,
       _respondToGiftRequest = respondToGiftRequest,
       _cancelGiftRequest = cancelGiftRequest,
       _timings = timings,
       _newKey = newKey,
       clock = now,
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
    on<CallGiftSendRequested>(_onGiftSend);
    on<CallGiftRequestAccepted>(_onGiftAccept);
    on<CallGiftRequestDeclined>(_onGiftDecline);
    on<CallGiftRequestSubmitted>(_onGiftSubmit);
    on<CallGiftRequestCancelled>(_onGiftCancel);
    on<ActiveCallGiftRequestExpiryDue>(_onGiftExpiry);
    on<ActiveCallGiftCooldownDue>(_onGiftCooldownDue);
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
  final SendCallGift _sendGift;
  final RequestCallGift _requestGift;
  final RespondToCallGiftRequest _respondToGiftRequest;
  final CancelCallGiftRequest _cancelGiftRequest;
  final CallTimings _timings;
  final String Function() _newKey;

  /// The device clock; sheets read it too so countdowns can be tested.
  final DateTime Function() clock;

  /// Minimum gap between two exhaustion heartbeats.
  static const _exhaustionGap = Duration(seconds: 1);

  /// How long a dropped peer gets to come back before the server is asked.
  static const _peerGrace = Duration(seconds: 20);

  /// A token that ends this much before `funded_until` gets renewed.
  static const _fundedSlack = Duration(seconds: 1);

  /// Renew a token (callee, or a caller without billing) this close to its end.
  static const _expiryLead = Duration(seconds: 35);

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

  // ---- Gifts ----
  CallGiftBusy _giftBusy = CallGiftBusy.none;
  String? _giftFailureMessage;
  FailureKind? _giftFailureKind;
  int _giftFailureSeq = 0;
  CallGiftNotice _giftNotice = CallGiftNotice.none;
  int _giftNoticeCoins = 0;
  int _giftNoticeSeq = 0;

  // The request the expiry timer is armed for, and the call clock
  // (`_elapsed`) at which it ends.
  int? _armedRequestId;
  int _requestEndsAt = 0;

  // Refetches the call when her cooldown passes.
  Timer? _cooldownTimer;

  // A request that ran out locally; the panel hides it.
  int? _hiddenRequestId;

  // Last incoming request already announced.
  int? _announcedRequestId;
  Timer? _giftExpiryTimer;

  // Key of the last attempt that got no answer, what it was for, the coins
  // it moves, the coins already sent when it was made and the call clock at
  // which it stops being reused.
  String? _giftKey;
  String? _giftKeyFor;
  int _giftKeyCoins = 0;
  int _giftKeyBaseSent = 0;
  int _giftKeyUntil = 0;

  /// How long (call seconds) a key survives a failed attempt.
  static const _giftKeySeconds = 30;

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

  // When the token the engine holds stops working, and the funded_until a
  // renewal was already started for (one renewal per change of it).
  DateTime? _tokenExpiresAt;
  DateTime? _fundedRenewalFor;
  bool _serverCheck = false;
  bool _serverCheckPending = false;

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
    _tokenExpiresAt = session.rtc.expiresAt;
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
      _elapsed = session.call.durationSeconds;
      _trackGifts(null, session.call);
      _call = session.call;
      _rtc = session.rtc;
      _tokenExpiresAt = session.rtc.expiresAt;
      _balance = session.call.billing?.balance;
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
    Emitter<ActiveCallState> emit, {
    bool giftQuiet = false,
  }) async {
    if (latest.status.isTerminal) {
      await _finish(emit, reason: _endReason(latest), notifyServer: false);
      return;
    }
    final billing = latest.billing;
    _reportBalance(billing?.balance);
    final wasRinging = _phase == _Phase.ringing;
    final ongoing = latest.status == CallStatus.ongoing;
    _trackGifts(_call, latest, quiet: giftQuiet);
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
    _renewTokenIfNeeded(latest);
  }

  /// Renews the RTC token when it would end before the paid time does. The
  /// server funds the next minute shortly before the current one ends (and
  /// after a top-up or a lifted pause) and caps each token at `funded_until`,
  /// so a token made earlier can run out while the caller still has coins.
  /// The callee has no billing block: she renews when her token is close to
  /// its end. Runs on every server update (heartbeats included).
  void _renewTokenIfNeeded(CallRecord latest) {
    final expires = _tokenExpiresAt;
    if (latest.status != CallStatus.ongoing ||
        _ending ||
        _engine == null ||
        _renewActive ||
        expires == null) {
      return;
    }
    final funded = latest.billing?.fundedUntil;
    final bool due;
    if (!latest.isIncoming && latest.isBillable && funded != null) {
      due =
          funded != _fundedRenewalFor &&
          funded.difference(expires) > _fundedSlack;
      if (due) _fundedRenewalFor = funded;
    } else {
      due = expires.difference(clock()) < _expiryLead;
    }
    if (due) _dispatch(const ActiveCallTokenRenewalDue(0));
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
    if (_phase != _Phase.ongoing) return;
    if (_serverCheck) {
      // A change arrived while a fetch is running: fetch once more after it.
      _serverCheckPending = true;
      return;
    }
    // An end, and gift and billing changes, come from here.
    _serverCheck = true;
    try {
      do {
        _serverCheckPending = false;
        final latest = await _getCall(call.id);
        if (isClosed || _phase != _Phase.ongoing || _call?.id != call.id) {
          return;
        }
        await _applyServerCall(latest, emit);
      } while (_serverCheckPending && _phase == _Phase.ongoing && !isClosed);
    } on Failure {
      // Heartbeats keep checking.
    } finally {
      _serverCheck = false;
      _serverCheckPending = false;
    }
  }

  // ---- Gifts ----

  CallGiftPanel _panel(CallRecord? call) {
    final request = call?.giftRequest;
    return CallGiftPanel(
      request: request != null && request.id == _hiddenRequestId
          ? null
          : request,
      options: call?.giftOptions,
      summary: call?.gifts,
      busy: _giftBusy,
      failureMessage: _giftFailureMessage,
      failureKind: _giftFailureKind,
      failureSeq: _giftFailureSeq,
      notice: _giftNotice,
      noticeCoins: _giftNoticeCoins,
      noticeSeq: _giftNoticeSeq,
    );
  }

  void _resetGifts() {
    _giftBusy = CallGiftBusy.none;
    _giftFailureMessage = null;
    _giftFailureKind = null;
    _giftFailureSeq = 0;
    _giftNotice = CallGiftNotice.none;
    _giftNoticeCoins = 0;
    _giftNoticeSeq = 0;
    _armedRequestId = null;
    _requestEndsAt = 0;
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _hiddenRequestId = null;
    _announcedRequestId = null;
    _giftExpiryTimer?.cancel();
    _giftExpiryTimer = null;
    _giftKey = null;
    _giftKeyFor = null;
    _giftKeyCoins = 0;
    _giftKeyBaseSent = 0;
    _giftKeyUntil = 0;
  }

  void _setNotice(CallGiftNotice notice, int coins) {
    _giftNotice = notice;
    _giftNoticeCoins = coins;
    _giftNoticeSeq++;
  }

  /// The call, when this member can take a gift action on it now.
  CallRecord? _giftCall({required bool caller}) {
    final call = _call;
    if (call == null ||
        _giftBusy != CallGiftBusy.none ||
        _phase != _Phase.ongoing ||
        _ending ||
        call.status != CallStatus.ongoing ||
        call.isIncoming == caller) {
      return null;
    }
    return call;
  }

  /// Compares gift data before and after a server update, raises the
  /// notices and arms the expiry timer for a new request. [quiet] mutes the
  /// "request gone" notice (the member withdrew or declined it).
  void _trackGifts(
    CallRecord? before,
    CallRecord latest, {
    bool quiet = false,
  }) {
    // Her own cancel is never reported back to her, even when a refresh
    // lands before the cancel's answer.
    quiet = quiet || _giftBusy == CallGiftBusy.cancelling;
    final previous = before?.giftRequest;
    final next = latest.giftRequest;
    final received =
        (latest.gifts?.coinsReceived ?? 0) -
        (before?.gifts?.coinsReceived ?? 0);
    if (before != null && received > 0) {
      _setNotice(CallGiftNotice.received, received);
    }
    if (next != null &&
        !next.mine &&
        next.id != previous?.id &&
        next.id != _announcedRequestId) {
      _announcedRequestId = next.id;
      _setNotice(CallGiftNotice.incomingRequest, next.coins);
    }
    if (before != null &&
        !quiet &&
        previous != null &&
        previous.mine &&
        next?.id != previous.id &&
        received <= 0 &&
        previous.id != _hiddenRequestId) {
      // Gone at (or just before) the time it was due to end: expired.
      final ranOut = _elapsed >= _requestEndsAt - 1;
      _setNotice(
        ranOut ? CallGiftNotice.expired : CallGiftNotice.declined,
        previous.coins,
      );
    }
    if (next == null) {
      _giftExpiryTimer?.cancel();
      _giftExpiryTimer = null;
      _armedRequestId = null;
      _hiddenRequestId = null;
    } else if (next.id != _armedRequestId) {
      _armedRequestId = next.id;
      final seconds = next.expiresInSeconds ?? _giftRequestSeconds;
      _requestEndsAt = _elapsed + (seconds < 0 ? 0 : seconds);
      _hiddenRequestId = null;
      _giftExpiryTimer?.cancel();
      final callId = latest.id;
      final requestId = next.id;
      _giftExpiryTimer = Timer(
        Duration(seconds: seconds < 0 ? 0 : seconds),
        () {
          if (_call?.id == callId) {
            _dispatch(ActiveCallGiftRequestExpiryDue(requestId));
          }
        },
      );
    }
    // A retained key is dropped once the gift it guarded shows up as sent.
    if (_giftKey != null &&
        _giftBusy == CallGiftBusy.none &&
        _giftKeyCoins > 0 &&
        (latest.gifts?.coinsSent ?? 0) - _giftKeyBaseSent >= _giftKeyCoins) {
      // The attempt that looked failed did land. Say so (the open sheet
      // closes on this notice), or he would send it again.
      _setNotice(CallGiftNotice.sent, _giftKeyCoins);
      _giftKey = null;
      _giftKeyFor = null;
    }
    _armCooldown(latest);
  }

  /// Refetches the call just after her cooldown ends, so asking is offered
  /// again at once instead of at the next heartbeat.
  void _armCooldown(CallRecord latest) {
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    final until = latest.giftOptions?.cooldownUntil;
    if (until == null || latest.status != CallStatus.ongoing) return;
    final wait = until.difference(clock());
    if (wait <= Duration.zero) return;
    final callId = latest.id;
    _cooldownTimer = Timer(wait + const Duration(milliseconds: 300), () {
      _cooldownTimer = null;
      if (_call?.id == callId) _dispatch(ActiveCallGiftCooldownDue(callId));
    });
  }

  Future<void> _onGiftCooldownDue(
    ActiveCallGiftCooldownDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    if (_call?.id != event.callId || _phase != _Phase.ongoing || _ending) {
      return;
    }
    await _refetchCall(event.callId, emit);
  }

  /// Used when the server gave no expiry for a request.
  static const _giftRequestSeconds = 60;

  Future<void> _onGiftExpiry(
    ActiveCallGiftRequestExpiryDue event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _call;
    final request = call?.giftRequest;
    if (call == null ||
        request == null ||
        request.id != event.requestId ||
        _hiddenRequestId == request.id ||
        _phase != _Phase.ongoing ||
        _ending) {
      return;
    }
    _hiddenRequestId = request.id;
    if (request.mine) _setNotice(CallGiftNotice.expired, request.coins);
    emit(_live());
    await _refetchCall(call.id, emit);
  }

  /// Fetches the call again so limits, cooldown and totals are current.
  Future<void> _refetchCall(int id, Emitter<ActiveCallState> emit) async {
    try {
      final latest = await _getCall(id);
      if (isClosed || _phase != _Phase.ongoing || _call?.id != id) return;
      await _applyServerCall(latest, emit);
    } on Failure {
      // The next heartbeat or realtime change refreshes it.
    }
  }

  /// The key for the attempt [kind]: reused only when the previous attempt
  /// for the same thing failed without an answer.
  String _keyFor(String kind, int coins) {
    if (_giftKey == null || _giftKeyFor != kind || _elapsed >= _giftKeyUntil) {
      _giftKey = _newKey();
      _giftKeyFor = kind;
      _giftKeyCoins = coins;
      _giftKeyBaseSent = _call?.gifts?.coinsSent ?? 0;
      _giftKeyUntil = _elapsed + _giftKeySeconds;
    }
    return _giftKey!;
  }

  /// Runs one gift action; [action] returns the updated call. [sentCoins] is
  /// set when the action sends coins (a send or an accept). [quiet] mutes
  /// the "request gone" notice for withdrawing or declining.
  Future<void> _runGift(
    CallRecord call,
    CallGiftBusy busy,
    Emitter<ActiveCallState> emit,
    Future<CallRecord> Function() action, {
    int? sentCoins,
    bool quiet = false,
  }) async {
    _giftBusy = busy;
    emit(_live());
    final CallRecord latest;
    try {
      latest = await action();
    } on Failure catch (failure) {
      if (isClosed) return;
      _giftBusy = CallGiftBusy.none;
      if (failure.isConnectionFailure) {
        // The gift may have landed: retry with the same key, but not forever.
        _giftKeyUntil = _elapsed + _giftKeySeconds;
      } else {
        _giftKey = null;
        _giftKeyFor = null;
      }
      if (failure.kind == FailureKind.unauthenticated) {
        await _finish(
          emit,
          reason: CallEndReason.sessionExpired,
          notifyServer: false,
        );
        return;
      }
      _giftFailureMessage = failure.serverMessage;
      _giftFailureKind = failure.kind;
      _giftFailureSeq++;
      if (_phase == _Phase.ongoing) emit(_live());
      if (const {409, 422, 429}.contains(failure.statusCode)) {
        await _refetchCall(call.id, emit);
      }
      return;
    }
    if (isClosed) return;
    _giftBusy = CallGiftBusy.none;
    _giftKey = null;
    _giftKeyFor = null;
    if (_call?.id != call.id || _phase != _Phase.ongoing) return;
    if (sentCoins != null) {
      final delta =
          (latest.gifts?.coinsSent ?? 0) - (_call?.gifts?.coinsSent ?? 0);
      _setNotice(CallGiftNotice.sent, delta > 0 ? delta : sentCoins);
    }
    await _applyServerCall(latest, emit, giftQuiet: quiet);
  }

  Future<void> _onGiftSend(
    CallGiftSendRequested event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    final key = _keyFor('send:${event.coins}', event.coins);
    await _runGift(
      call,
      CallGiftBusy.sending,
      emit,
      () => _sendGift(call.id, coins: event.coins, idempotencyKey: key),
      sentCoins: event.coins,
    );
  }

  Future<void> _onGiftAccept(
    CallGiftRequestAccepted event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    final key = _keyFor(
      'accept:${event.requestId}:${event.coins}',
      event.coins ?? call.giftRequest?.coins ?? 0,
    );
    await _runGift(
      call,
      CallGiftBusy.responding,
      emit,
      () => _respondToGiftRequest.accept(
        call.id,
        event.requestId,
        coins: event.coins,
        idempotencyKey: key,
      ),
      sentCoins: event.coins ?? call.giftRequest?.coins ?? 0,
    );
  }

  Future<void> _onGiftDecline(
    CallGiftRequestDeclined event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: true);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.responding,
      emit,
      () => _respondToGiftRequest.decline(call.id, event.requestId),
      quiet: true,
    );
  }

  Future<void> _onGiftSubmit(
    CallGiftRequestSubmitted event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: false);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.requesting,
      emit,
      () => _requestGift(call.id, coins: event.coins),
    );
  }

  Future<void> _onGiftCancel(
    CallGiftRequestCancelled event,
    Emitter<ActiveCallState> emit,
  ) async {
    final call = _giftCall(caller: false);
    if (call == null) return;
    await _runGift(
      call,
      CallGiftBusy.cancelling,
      emit,
      () => _cancelGiftRequest(call.id, event.requestId),
      quiet: true,
    );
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
      if (stillCurrent()) {
        await engine.renewToken(rtc.token);
        if (stillCurrent()) _tokenExpiresAt = rtc.expiresAt;
      }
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
        // A later onTokenPrivilegeWillExpire / onRequestToken, or the next
        // heartbeat check, tries again.
        _renewActive = false;
        _fundedRenewalFor = null;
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
    _tokenExpiresAt = null;
    _fundedRenewalFor = null;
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
    _resetGifts();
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
        gift: _panel(call),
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
        gift: _panel(call),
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
      gift: _panel(call),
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
    _giftExpiryTimer?.cancel();
    _giftExpiryTimer = null;
    _cooldownTimer?.cancel();
    _cooldownTimer = null;
    _armedRequestId = null;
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
