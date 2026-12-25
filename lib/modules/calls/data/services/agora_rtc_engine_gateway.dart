import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/widgets.dart';

import '../../domain/services/rtc_engine.dart';
import 'audio_route_policy.dart';
import 'rtc_video_views.dart';

/// [RtcEngineGateway] over `agora_rtc_engine` 6.6.4. One instance per call.
class AgoraRtcEngineGateway implements RtcEngineGateway, RtcVideoViews {
  RtcEngine? _engine;
  RtcEngineEventHandler? _handler;
  bool _viewsReady = false;
  Widget? _localView;
  final _remoteViews = <int, Widget>{};
  final _controller = StreamController<RtcEvent>.broadcast();
  bool _released = false;

  // What the member wants. Kept here so a toggle made before the channel is
  // joined is applied right after the join, never lost or overridden.
  bool _video = false;
  bool _muted = false;
  bool _cameraOff = false;
  AudioRoutePolicy _route = AudioRoutePolicy(speakerWish: false);
  bool _joined = false;
  bool _joining = false;

  // A local camera preview started before the join (outgoing video call while
  // it rings). Nothing is published until the channel is joined.
  bool _previewing = false;
  bool _previewCaptureOff = false;

  // What was actually handed to the engine (the join options, or the last
  // successful toggle). A wish that differs from these is still to apply.
  bool _publishedMuted = false;
  bool _publishedCameraOff = false;

  // The channel of the join, kept so a rejoin with a fresh token can reuse it.
  String? _channelId;
  int? _uid;

  // Toggles run one after the other, each applying the wish as it is when
  // its turn comes, so two quick taps can never interleave native calls.
  Future<void> _queue = Future<void>.value();

  Future<void> _serial(Future<void> Function() action) {
    final run = _queue.then((_) => action());
    _queue = run.then<void>((_) {}, onError: (Object _) {});
    return run;
  }

  @override
  Stream<RtcEvent> get events => _controller.stream;

  void _emit(RtcEvent event) {
    if (!_controller.isClosed) _controller.add(event);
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
    // Hung up before the join even started.
    if (_released) return;
    _joining = true;
    _video = video;
    _muted = muted;
    _cameraOff = cameraOff;
    _route = AudioRoutePolicy(speakerWish: speakerOn);
    // The engine of the ringing preview is reused, never initialized twice.
    final engine = await _ensureEngine(appId);
    if (_released) return;
    final handler = RtcEngineEventHandler(
      onJoinChannelSuccess: (connection, elapsed) {
        _emit(const RtcJoined());
        // The local audio route is ready only now; a sync made earlier
        // (right after joinChannel returned) may have hit ERR_NOT_READY.
        if (_joined) {
          unawaited(_attempt('speaker', () => _syncSpeaker(explicit: false)));
        }
      },
      onUserJoined: (connection, remoteUid, elapsed) =>
          _emit(RtcRemoteJoined(remoteUid)),
      onUserOffline: (connection, remoteUid, reason) => _emit(
        RtcRemoteOffline(
          remoteUid,
          dropped: reason == UserOfflineReasonType.userOfflineDropped,
        ),
      ),
      onConnectionStateChanged: (connection, state, reason) =>
          _emit(RtcLinkChanged(_mapState(state), reason: _mapReason(reason))),
      onTokenPrivilegeWillExpire: (connection, token) =>
          _emit(const RtcTokenWillExpire()),
      onRequestToken: (connection) => _emit(const RtcTokenExpired()),
      onError: (code, message) => _emit(RtcFailure('$code $message')),
      onRemoteVideoStateChanged: (connection, remoteUid, state, reason, _) {
        // Only the peer's own camera switch counts; freezes and network
        // trouble are not "camera off".
        final off =
            state == RemoteVideoState.remoteVideoStateStopped &&
            reason == RemoteVideoStateReason.remoteVideoStateReasonRemoteMuted;
        final on =
            (state == RemoteVideoState.remoteVideoStateDecoding ||
                state == RemoteVideoState.remoteVideoStateStarting) &&
            reason != RemoteVideoStateReason.remoteVideoStateReasonLocalMuted;
        if (off || on) _emit(RtcRemoteVideoChanged(remoteUid, off: off));
      },
      onRemoteAudioStateChanged: (connection, remoteUid, state, reason, _) {
        final muted =
            state == RemoteAudioState.remoteAudioStateStopped &&
            reason == RemoteAudioStateReason.remoteAudioReasonRemoteMuted;
        final on =
            (state == RemoteAudioState.remoteAudioStateDecoding ||
                state == RemoteAudioState.remoteAudioStateStarting) &&
            reason != RemoteAudioStateReason.remoteAudioReasonLocalMuted;
        if (muted || on) _emit(RtcRemoteAudioChanged(remoteUid, muted: muted));
      },
      onAudioRoutingChanged: (route) {
        // A headset removed: bring back the wished route (the call type's
        // default or the last toggle) instead of whatever the OS picked.
        final restore = _route.routeChanged(route);
        _emit(
          RtcAudioRouteChanged(speaker: AudioRoutePolicy.isSpeakerRoute(route)),
        );
        if (restore && _joined) {
          unawaited(_attempt('speaker', () => _syncSpeaker(explicit: true)));
        }
      },
    );
    _handler = handler;
    engine.registerEventHandler(handler);
    await engine.enableAudio();
    if (_released) return;
    // The camera state the capture below really starts with. A toggle made
    // while this setup is awaiting keeps it from being the baseline, so the
    // post-join sync applies it.
    final captureOff = _cameraOff;
    if (video) {
      if (_previewing) {
        // Already capturing: only follow a toggle made since the preview.
        if (captureOff != _previewCaptureOff) {
          await _drivePreview(engine, captureOff);
          _previewCaptureOff = captureOff;
        }
      } else {
        await engine.enableVideo();
        if (_released) return;
        if (captureOff) {
          await engine.enableLocalVideo(false);
        } else {
          await engine.startPreview();
        }
      }
      if (_released) return;
    }
    _viewsReady = true;
    await engine.setDefaultAudioRouteToSpeakerphone(_route.speakerWish);
    if (_released) return;
    // The state the options below really carry.
    _publishedMuted = _muted;
    _publishedCameraOff = captureOff;
    _channelId = channel;
    _uid = uid;
    await engine.joinChannel(
      token: token,
      channelId: channel,
      uid: uid,
      options: ChannelMediaOptions(
        channelProfile: ChannelProfileType.channelProfileCommunication,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        publishMicrophoneTrack: !_muted,
        publishCameraTrack: video && !captureOff,
        autoSubscribeAudio: true,
        autoSubscribeVideo: video,
      ),
    );
    if (_released) return;
    _joined = true;
    // A toggle made while the join was running is applied now. The speaker
    // is set again after the join so the route is the wanted one, but never
    // forced over a headset. None of this may fail the join itself.
    try {
      await _syncMuted();
    } catch (error) {
      // The sync rolled back to what is really published: tell the call, or
      // it keeps showing "muted" while the microphone is being sent.
      debugPrint('Agora microphone setup after join failed: $error');
      _emit(RtcMuteStateChanged(muted: _muted));
    }
    await _attempt('camera', _syncCamera);
    await _attempt('speaker', () => _syncSpeaker(explicit: false));
  }

  Future<RtcEngine> _ensureEngine(String appId) async {
    final existing = _engine;
    if (existing != null) return existing;
    final engine = createAgoraRtcEngine();
    // Known to release() from the start, so a hang-up during the setup
    // below frees the engine (camera, microphone) instead of leaking it.
    _engine = engine;
    await engine.initialize(
      RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );
    return engine;
  }

  @override
  Future<void> startPreview({
    required String appId,
    bool cameraOff = false,
  }) async {
    if (_released || _engine != null) return;
    _video = true;
    _cameraOff = cameraOff;
    final engine = await _ensureEngine(appId);
    if (_released) return;
    await engine.enableVideo();
    if (_released) return;
    // A toggle made during the setup is the baseline.
    final captureOff = _cameraOff;
    if (captureOff) {
      await engine.enableLocalVideo(false);
    } else {
      await engine.startPreview();
    }
    if (_released) return;
    _previewCaptureOff = captureOff;
    _previewing = true;
    _viewsReady = true;
  }

  Future<void> _attempt(String what, Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('Agora $what setup after join failed: $error');
    }
  }

  // The publish option and the mute call are always set to the same value:
  // a track is sent only while both allow it, so either alone could leave a
  // muted microphone or a dark camera that cannot be switched back on.
  Future<void> _syncMuted() => _serial(() async {
    final engine = _engine;
    if (engine == null || !_joined || _released) return;
    final muted = _muted;
    if (muted == _publishedMuted) return;
    try {
      await engine.updateChannelMediaOptions(
        ChannelMediaOptions(publishMicrophoneTrack: !muted),
      );
      await engine.muteLocalAudioStream(muted);
      _publishedMuted = muted;
    } catch (_) {
      // Half applied: put the engine back to what was published so the
      // member's state (reverted by the caller) matches what is sent.
      _muted = _publishedMuted;
      try {
        await engine.updateChannelMediaOptions(
          ChannelMediaOptions(publishMicrophoneTrack: !_publishedMuted),
        );
        await engine.muteLocalAudioStream(_publishedMuted);
      } catch (error) {
        debugPrint('Agora microphone rollback failed: $error');
      }
      rethrow;
    }
  });

  /// Off stops the capture (camera indicator off) and the stream; on starts
  /// capture and the preview again and resumes publishing.
  Future<void> _syncCamera() => _serial(() async {
    final engine = _engine;
    if (engine == null || _released || !_video) return;
    if (!_joined) {
      await _syncPreviewCamera(engine);
      return;
    }
    final off = _cameraOff;
    if (off == _publishedCameraOff) return;
    try {
      await _driveCamera(engine, off);
      _publishedCameraOff = off;
    } catch (_) {
      _cameraOff = _publishedCameraOff;
      try {
        await _driveCamera(engine, _publishedCameraOff);
      } catch (error) {
        debugPrint('Agora camera rollback failed: $error');
      }
      rethrow;
    }
  });

  // The camera toggle while the call still rings: only the local capture
  // changes, nothing is published.
  Future<void> _syncPreviewCamera(RtcEngine engine) async {
    if (!_previewing || _joining) return;
    final off = _cameraOff;
    if (off == _previewCaptureOff) return;
    try {
      await _drivePreview(engine, off);
      _previewCaptureOff = off;
    } catch (_) {
      _cameraOff = _previewCaptureOff;
      rethrow;
    }
  }

  Future<void> _drivePreview(RtcEngine engine, bool off) async {
    if (off) {
      await engine.enableLocalVideo(false);
      _localView = null;
    } else {
      await engine.enableLocalVideo(true);
      await engine.startPreview();
    }
  }

  Future<void> _driveCamera(RtcEngine engine, bool off) async {
    if (off) {
      await engine.updateChannelMediaOptions(
        const ChannelMediaOptions(publishCameraTrack: false),
      );
      await engine.muteLocalVideoStream(true);
      await engine.enableLocalVideo(false);
      // The next local view gets a fresh renderer.
      _localView = null;
    } else {
      await engine.enableLocalVideo(true);
      await engine.startPreview();
      await engine.muteLocalVideoStream(false);
      await engine.updateChannelMediaOptions(
        const ChannelMediaOptions(publishCameraTrack: true),
      );
    }
  }

  Future<void> _syncSpeaker({required bool explicit}) => _serial(() async {
    final engine = _engine;
    if (engine == null || !_joined || _released) return;
    if (!_route.mayApply(explicit: explicit)) return;
    // The default route was set before the join; skip the call when the
    // route already is the wished one (some devices answer it with
    // ERR_NOT_READY although nothing has to change).
    if (await _speakerIs(engine, _route.speakerWish)) return;
    try {
      await engine.setEnableSpeakerphone(_route.speakerWish);
    } on AgoraRtcException catch (error) {
      if (error.code != _errNotReady) rethrow;
      // ERR_NOT_READY: the audio route is not up yet. One retry.
      await Future<void>.delayed(_notReadyRetryDelay);
      if (_released || _engine != engine) return;
      if (await _speakerIs(engine, _route.speakerWish)) return;
      try {
        await engine.setEnableSpeakerphone(_route.speakerWish);
      } on AgoraRtcException catch (retryError) {
        if (retryError.code != _errNotReady) rethrow;
        // Still not ready: the default route set before the join applies,
        // and the next route change syncs it again. Not a failure.
      }
    }
  });

  /// Whether the speakerphone already is [on]; false when it cannot be read.
  Future<bool> _speakerIs(RtcEngine engine, bool on) async {
    try {
      return await engine.isSpeakerphoneEnabled() == on;
    } catch (_) {
      return false;
    }
  }

  static const _errNotReady = -3;
  static const _notReadyRetryDelay = Duration(milliseconds: 400);

  static RtcLinkState _mapState(ConnectionStateType state) => switch (state) {
    ConnectionStateType.connectionStateConnecting => RtcLinkState.connecting,
    ConnectionStateType.connectionStateConnected => RtcLinkState.connected,
    ConnectionStateType.connectionStateReconnecting =>
      RtcLinkState.reconnecting,
    ConnectionStateType.connectionStateFailed => RtcLinkState.failed,
    ConnectionStateType.connectionStateDisconnected =>
      RtcLinkState.disconnected,
  };

  static RtcLinkReason _mapReason(ConnectionChangedReasonType reason) =>
      switch (reason) {
        ConnectionChangedReasonType.connectionChangedBannedByServer =>
          RtcLinkReason.bannedByServer,
        ConnectionChangedReasonType.connectionChangedInvalidToken =>
          RtcLinkReason.invalidToken,
        ConnectionChangedReasonType.connectionChangedTokenExpired =>
          RtcLinkReason.tokenExpired,
        ConnectionChangedReasonType.connectionChangedRejectedByServer =>
          RtcLinkReason.rejectedByServer,
        ConnectionChangedReasonType.connectionChangedLeaveChannel =>
          RtcLinkReason.leftChannel,
        ConnectionChangedReasonType.connectionChangedLost => RtcLinkReason.lost,
        _ => RtcLinkReason.other,
      };

  @override
  Future<void> setMuted(bool muted) async {
    _muted = muted;
    await _syncMuted();
  }

  @override
  Future<void> setCameraOff(bool off) async {
    _cameraOff = off;
    await _syncCamera();
  }

  /// A member's tap: the loudspeaker or back to the earpiece. The engine
  /// ignores it while a headset plays the audio, so the tap is dropped then;
  /// either way the real route is reported back so the button never lies.
  @override
  Future<void> setSpeakerphone(bool on) async {
    if (_route.choose(on)) {
      await _syncSpeaker(explicit: true);
    }
    await _reportSpeaker();
  }

  /// Emits what the speaker button has to show: never on over a headset,
  /// otherwise what the engine says.
  Future<void> _reportSpeaker() async {
    final engine = _engine;
    if (engine == null || !_joined || _released) return;
    var actual = false;
    if (!_route.headset) {
      try {
        actual = await engine.isSpeakerphoneEnabled();
      } catch (error) {
        debugPrint('Agora speakerphone state failed: $error');
        return;
      }
    }
    _emit(RtcAudioRouteChanged(speaker: actual && !_route.headset));
  }

  @override
  Future<void> switchCamera() async {
    final engine = _engine;
    // The camera runs from the preview on; no need to wait for the join.
    if (engine == null || !_viewsReady || !_video || _cameraOff) return;
    await _serial(() async {
      // A hang-up may have released the engine while this waited its turn.
      if (_released) return;
      await engine.switchCamera();
    });
  }

  @override
  Future<void> renewToken(String token) async => _engine?.renewToken(token);

  @override
  Future<void> rejoin(String token) async {
    final engine = _engine;
    final channel = _channelId;
    final uid = _uid;
    if (engine == null || channel == null || uid == null || _released) return;
    await _serial(() async {
      if (_released) return;
      await engine.leaveChannel();
      if (_released) return;
      await engine.joinChannel(
        token: token,
        channelId: channel,
        uid: uid,
        options: ChannelMediaOptions(
          channelProfile: ChannelProfileType.channelProfileCommunication,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          publishMicrophoneTrack: !_publishedMuted,
          publishCameraTrack: _video && !_publishedCameraOff,
          autoSubscribeAudio: true,
          autoSubscribeVideo: _video,
        ),
      );
    });
  }

  @override
  Future<void> leave() async {
    try {
      await _engine?.leaveChannel();
    } catch (error) {
      debugPrint('Agora leaveChannel failed: $error');
    }
  }

  @override
  Future<void> release() async {
    if (_released) return;
    _released = true;
    final engine = _engine;
    _engine = null;
    _joined = false;
    _viewsReady = false;
    _previewing = false;
    _localView = null;
    _remoteViews.clear();
    try {
      final handler = _handler;
      if (engine != null && handler != null) {
        engine.unregisterEventHandler(handler);
      }
      if (engine != null && _video) {
        try {
          await engine.stopPreview();
        } catch (error) {
          debugPrint('Agora stopPreview failed: $error');
        }
      }
      await engine?.release();
    } catch (error) {
      debugPrint('Agora release failed: $error');
    }
    await _controller.close();
  }

  // Views are cached: the call screen rebuilds every second and recreating
  // the platform view each time would make the video flicker.
  @override
  Widget localView() {
    final engine = _engine;
    if (engine == null || !_viewsReady) return const SizedBox.shrink();
    return _localView ??= AgoraVideoView(
      controller: VideoViewController(
        rtcEngine: engine,
        canvas: const VideoCanvas(uid: 0),
      ),
    );
  }

  @override
  Widget remoteView({required int uid, required String channel}) {
    final engine = _engine;
    if (engine == null || !_viewsReady) return const SizedBox.shrink();
    return _remoteViews[uid] ??= AgoraVideoView(
      controller: VideoViewController.remote(
        rtcEngine: engine,
        canvas: VideoCanvas(uid: uid),
        connection: RtcConnection(channelId: channel),
      ),
    );
  }
}
