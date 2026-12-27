import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:luvzy_app/modules/calls/data/services/rtc_video_views.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_alerts.dart';
import 'package:luvzy_app/modules/calls/domain/entities/call_outcomes.dart';
import 'package:luvzy_app/modules/calls/domain/entities/incoming_call_system_action.dart';
import 'package:luvzy_app/modules/calls/domain/entities/ongoing_call_ui.dart';
import 'package:luvzy_app/modules/calls/domain/services/call_device_services.dart';
import 'package:luvzy_app/modules/calls/domain/services/rtc_engine.dart';

import '../core/fake_http_adapter.dart';

/// A [FakeHttpAdapter] that can hold back the answer for chosen paths until
/// released, to exercise in-flight request races.
class GatedHttpAdapter extends FakeHttpAdapter {
  final _gates = <String, Completer<void>>{};

  /// Every request path that reached the adapter, including held ones.
  final started = <String>[];

  /// Holds answers for [path] (without the API prefix) until [release].
  void hold(String path) => _gates[path] = Completer<void>();

  void release(String path) {
    final gate = _gates.remove(path);
    if (gate != null && !gate.isCompleted) gate.complete();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path.replaceFirst('/api/mobile/v1', '');
    started.add(path);
    final gate = _gates[path];
    if (gate != null) await gate.future;
    return super.fetch(options, requestStream, cancelFuture);
  }
}

class FakePermissions implements CallPermissions {
  FakePermissions([this.result = CallPermissionResult.granted]);

  CallPermissionResult result;
  final requested = <bool>[];
  int settingsOpened = 0;

  @override
  Future<CallPermissionResult> request({required bool video}) async {
    requested.add(video);
    return result;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// Records the ringback the caller would hear.
class FakeRingback implements CallRingback {
  /// The `speaker` argument of every start, in order.
  final starts = <bool>[];

  /// The `speaker` argument of every restart, in order.
  final restarts = <bool>[];
  int stops = 0;

  /// Whether the tone is sounding now (a start not yet followed by a stop).
  bool playing = false;

  @override
  Future<void> start({required bool speaker}) async {
    starts.add(speaker);
    playing = true;
  }

  @override
  Future<void> restart({required bool speaker}) async {
    restarts.add(speaker);
    playing = true;
  }

  @override
  Future<void> stop() async {
    stops++;
    playing = false;
  }
}

class FakeBackgroundService implements CallBackgroundService {
  /// The `video` argument of every start, in order.
  final starts = <bool>[];
  int stops = 0;

  /// Holds `start` until completed (a platform that is slow to start).
  Completer<void>? startGate;

  @override
  Future<void> start({required bool video}) async {
    starts.add(video);
    await startGate?.future;
  }

  @override
  Future<void> stop() async => stops++;
}

/// The notification/Picture-in-Picture side of the call: records every
/// snapshot the bloc pushes and lets a test raise actions.
class FakeOngoingCallControls implements OngoingCallControls {
  final _actions = StreamController<CallControlAction>.broadcast();

  /// Every snapshot sent, in order.
  final updates = <OngoingCallSnapshot>[];

  /// The last snapshot sent, or `none` before the first.
  OngoingCallSnapshot get last =>
      updates.isEmpty ? OngoingCallSnapshot.none : updates.last;

  /// Raises [action] as if the member tapped it outside the app UI.
  void raise(CallControlAction action) => _actions.add(action);

  @override
  Stream<CallControlAction> get actions => _actions.stream;

  @override
  Future<void> update(OngoingCallSnapshot snapshot) async =>
      updates.add(snapshot);

  Future<void> dispose() => _actions.close();
}

/// A scripted Picture-in-Picture window.
class FakeCallPictureInPicture implements CallPictureInPicture {
  final _changes = StreamController<CallPipChange>.broadcast();

  /// What `status` answers.
  CallPipStatus statusValue = const CallPipStatus(
    available: true,
    pipSupported: true,
    inPip: false,
  );

  /// What `minimize` answers.
  CallMinimizeResult minimizeResult = CallMinimizeResult.pictureInPicture;

  /// Every `setAllowed` value, in order.
  final allowedLog = <bool>[];
  int minimizes = 0;

  /// The window entered or left Picture-in-Picture.
  void emitChange({required bool inPip, bool dismissed = false}) =>
      _changes.add(CallPipChange(inPip: inPip, dismissed: dismissed));

  @override
  Future<CallPipStatus> status() async => statusValue;

  @override
  Stream<CallPipChange> get changes => _changes.stream;

  @override
  Future<void> setAllowed(bool allowed) async => allowedLog.add(allowed);

  @override
  Future<CallMinimizeResult> minimize() async {
    minimizes++;
    return minimizeResult;
  }

  Future<void> dispose() => _changes.close();
}

/// A service the platform refuses: both calls throw.
class ThrowingBackgroundService extends FakeBackgroundService {
  @override
  Future<void> start({required bool video}) async =>
      throw StateError('foreground service refused');

  @override
  Future<void> stop() async => throw StateError('stop failed');
}

/// Records what the call asks of the media engine. Its views are coloured
/// stand-ins keyed `local-view` and `remote-view`.
class FakeRtc implements RtcEngineGateway, RtcVideoViews {
  final _events = StreamController<RtcEvent>.broadcast();
  bool joined = false;
  bool left = false;
  bool released = false;
  int releaseCount = 0;
  bool? joinedVideo;
  String? joinedChannel;
  String? joinedToken;
  int? joinedUid;
  String? appId;
  bool? muted;
  bool? cameraOff;
  bool? speakerOn;
  int switches = 0;

  /// The ringing preview: started before the join, never publishes, stopped
  /// on release. `initCount` counts engine initializations (preview or join).
  bool previewing = false;
  int previewStarts = 0;
  String? previewAppId;
  bool failPreview = false;
  int initCount = 0;
  bool _initialized = false;

  /// The media state the call asked for in `join`.
  bool? joinedMuted;
  bool? joinedCameraOff;
  bool? joinedSpeakerOn;

  /// Make the matching control throw, like an engine that refuses it.
  bool failMute = false;
  bool failCamera = false;
  bool failSpeaker = false;
  bool failFlip = false;

  /// Make `leave` never finish (a hung SDK call) or throw.
  bool hangLeave = false;
  bool throwLeave = false;

  /// Holds `join` until completed. Once released the join throws, as the
  /// real SDK does when its engine was released under it.
  Completer<void>? joinGate;

  /// Holds the camera toggle until completed; every request is logged.
  Completer<void>? cameraGate;
  final cameraCalls = <bool>[];
  final renewedTokens = <String>[];

  @override
  Stream<RtcEvent> get events => _events.stream;

  void emit(RtcEvent event) => _events.add(event);

  @override
  Future<void> startPreview({
    required String appId,
    bool cameraOff = false,
  }) async {
    if (failPreview) throw StateError('preview refused');
    if (!_initialized) initCount++;
    _initialized = true;
    previewAppId = appId;
    previewStarts++;
    previewing = !cameraOff;
    this.cameraOff = cameraOff;
  }

  @override
  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
    bool muted = false,
    bool cameraOff = false,
    bool speakerOn = false,
  }) async {
    if (!_initialized) initCount++;
    _initialized = true;
    joinedMuted = muted;
    joinedCameraOff = cameraOff;
    joinedSpeakerOn = speakerOn;
    final releasesBefore = releaseCount;
    await joinGate?.future;
    if (releaseCount != releasesBefore) {
      throw StateError('engine released during join');
    }
    joined = true;
    this.appId = appId;
    joinedToken = token;
    joinedChannel = channel;
    joinedUid = uid;
    joinedVideo = video;
  }

  @override
  Future<void> setMuted(bool value) async {
    if (failMute) throw StateError('mute refused');
    muted = value;
  }

  @override
  Future<void> setCameraOff(bool value) async {
    cameraCalls.add(value);
    await cameraGate?.future;
    if (failCamera) throw StateError('camera refused');
    cameraOff = value;
    if (previewStarts > 0) previewing = !value;
  }

  @override
  Future<void> setSpeakerphone(bool value) async {
    if (failSpeaker) throw StateError('speaker refused');
    speakerOn = value;
  }

  @override
  Future<void> switchCamera() async {
    if (failFlip) throw StateError('flip refused');
    switches++;
  }

  @override
  Future<void> renewToken(String token) async => renewedTokens.add(token);

  final rejoinedTokens = <String>[];

  @override
  Future<void> rejoin(String token) async => rejoinedTokens.add(token);

  @override
  Future<void> leave() async {
    if (hangLeave) await Completer<void>().future;
    if (throwLeave) throw StateError('leave failed');
    left = true;
  }

  @override
  Future<void> release() async {
    released = true;
    previewing = false;
    releaseCount++;
    if (!_events.isClosed) unawaited(_events.close());
  }

  /// Counting views: each view is a stateful widget that records how many are
  /// mounted (`remoteLive`, peak `remoteMaxLive`) and how often one was
  /// created (`remoteInits`, `localInits`), to prove a view is never rebuilt
  /// or mounted twice.
  bool countViews = false;
  int remoteInits = 0;
  int remoteLive = 0;
  int remoteMaxLive = 0;
  int localInits = 0;
  int localLive = 0;

  @override
  Widget localView() => countViews
      ? _CountingView(
          key: const ValueKey('local-view'),
          color: Colors.indigo,
          onInit: () {
            localInits++;
            localLive++;
          },
          onDispose: () => localLive--,
        )
      : const ColoredBox(key: ValueKey('local-view'), color: Colors.indigo);

  @override
  Widget remoteView({required int uid, required String channel}) => countViews
      ? _CountingView(
          key: const ValueKey('remote-view'),
          color: Colors.teal,
          onInit: () {
            remoteInits++;
            remoteLive++;
            if (remoteLive > remoteMaxLive) remoteMaxLive = remoteLive;
          },
          onDispose: () => remoteLive--,
        )
      : const ColoredBox(key: ValueKey('remote-view'), color: Colors.teal);
}

class _CountingView extends StatefulWidget {
  const _CountingView({
    required this.color,
    required this.onInit,
    required this.onDispose,
    super.key,
  });

  final Color color;
  final VoidCallback onInit;
  final VoidCallback onDispose;

  @override
  State<_CountingView> createState() => _CountingViewState();
}

class _CountingViewState extends State<_CountingView> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  void dispose() {
    widget.onDispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(color: widget.color);
}

/// An engine whose join fails.
class FailingJoinRtc extends FakeRtc {
  @override
  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
    bool muted = false,
    bool cameraOff = false,
    bool speakerOn = false,
  }) async => throw StateError('join failed');
}

/// The system side of the incoming call: records what the bloc asks and
/// lets a test raise actions.
class FakeIncomingCallSystemUi implements IncomingCallSystemUi {
  /// Returned once by `takeLaunchAction` (a cold start from a notification).
  IncomingCallSystemAction? launch;
  final dismissed = <int>[];
  final ringStarted = <int>[];
  final ringStopped = <int>[];
  final inProgress = <bool>[];
  final _actions = StreamController<IncomingCallSystemAction>.broadcast();

  void raise(IncomingCallSystemActionKind kind, int callId) =>
      _actions.add(IncomingCallSystemAction(kind, callId));

  @override
  Future<IncomingCallSystemAction?> takeLaunchAction() async {
    final action = launch;
    launch = null;
    return action;
  }

  @override
  Stream<IncomingCallSystemAction> get actions => _actions.stream;

  @override
  Future<void> dismiss(int callId) async => dismissed.add(callId);

  @override
  Future<void> startRing(int callId) async => ringStarted.add(callId);

  @override
  Future<void> stopRing(int callId) async => ringStopped.add(callId);

  @override
  Future<void> setCallInProgress(bool active) async => inProgress.add(active);

  /// What `readiness` answers; tests change it between calls.
  CallAlertsReadiness readinessNow = CallAlertsReadiness.ready;
  final openedSettings = <CallAlertsSetting>[];

  @override
  Future<CallAlertsReadiness> readiness() async => readinessNow;

  @override
  Future<void> openSettings(CallAlertsSetting setting) async =>
      openedSettings.add(setting);
}

/// The notification permission prompt: answers [result] and, like the
/// system, turns notifications on in [systemUi] when granted.
class FakeCallAlertsPermission implements CallAlertsPermission {
  FakeCallAlertsPermission(this.systemUi);

  final FakeIncomingCallSystemUi systemUi;
  CallAlertsPermissionResult result = CallAlertsPermissionResult.granted;
  int requests = 0;

  @override
  Future<CallAlertsPermissionResult> request() async {
    requests++;
    if (result == CallAlertsPermissionResult.granted) {
      final now = systemUi.readinessNow;
      systemUi.readinessNow = CallAlertsReadiness(
        notifications: true,
        fullScreen: now.fullScreen,
      );
    }
    return result;
  }
}

class FakeCallAlertsPreferences implements CallAlertsPreferences {
  bool autoPrompted = false;
  bool wasExplained = false;

  @override
  Future<bool> claimAutoPrompt() async {
    if (autoPrompted) return false;
    autoPrompted = true;
    return true;
  }

  @override
  Future<bool> explained() async => wasExplained;

  @override
  Future<void> markExplained() async => wasExplained = true;

  bool batteryDismissed = false;

  @override
  Future<bool> batteryAdviceDismissed() async => batteryDismissed;

  @override
  Future<void> dismissBatteryAdvice() async => batteryDismissed = true;
}

/// The device lock screen: [locked] says whether it is up, [dismissResult]
/// what the member answers when asked to unlock. Every visibility report of
/// the call page is logged.
class FakeCallKeyguard implements CallKeyguard {
  bool locked = false;
  bool dismissResult = true;
  int dismissRequests = 0;
  final visibility = <bool>[];

  @override
  Future<bool> isLocked() async => locked;

  @override
  Future<bool> requestDismiss() async {
    dismissRequests++;
    if (dismissResult) locked = false;
    return dismissResult;
  }

  @override
  Future<void> setCallScreenVisible(bool visible) async =>
      visibility.add(visible);
}
