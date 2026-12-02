import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/widgets.dart';

import '../../domain/services/rtc_engine.dart';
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
  }) async {
    final engine = createAgoraRtcEngine();
    await engine.initialize(
      RtcEngineContext(
        appId: appId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ),
    );
    final handler = RtcEngineEventHandler(
      onJoinChannelSuccess: (connection, elapsed) => _emit(const RtcJoined()),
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
    );
    _handler = handler;
    _engine = engine;
    engine.registerEventHandler(handler);
    await engine.enableAudio();
    if (video) {
      await engine.enableVideo();
      await engine.startPreview();
    }
    _viewsReady = true;
    await engine.setDefaultAudioRouteToSpeakerphone(video);
    await engine.joinChannel(
      token: token,
      channelId: channel,
      uid: uid,
      options: ChannelMediaOptions(
        channelProfile: ChannelProfileType.channelProfileCommunication,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        publishMicrophoneTrack: true,
        publishCameraTrack: video,
        autoSubscribeAudio: true,
        autoSubscribeVideo: video,
      ),
    );
  }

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
  Future<void> setMuted(bool muted) async =>
      _engine?.muteLocalAudioStream(muted);

  /// Turning the camera off both stops publishing and stops capturing, so the
  /// camera indicator goes off.
  @override
  Future<void> setCameraOff(bool off) async {
    final engine = _engine;
    if (engine == null) return;
    await engine.muteLocalVideoStream(off);
    await engine.enableLocalVideo(!off);
  }

  /// Bluetooth and wired headsets keep being routed automatically by Agora;
  /// this only chooses between the loudspeaker and the earpiece.
  @override
  Future<void> setSpeakerphone(bool on) async {
    try {
      await _engine?.setEnableSpeakerphone(on);
    } catch (error) {
      debugPrint('Agora setEnableSpeakerphone failed: $error');
    }
  }

  @override
  Future<void> switchCamera() async => _engine?.switchCamera();

  @override
  Future<void> renewToken(String token) async => _engine?.renewToken(token);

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
    _viewsReady = false;
    _localView = null;
    _remoteViews.clear();
    try {
      final handler = _handler;
      if (engine != null && handler != null) {
        engine.unregisterEventHandler(handler);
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
