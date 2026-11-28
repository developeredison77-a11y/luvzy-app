import 'dart:async';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RtcLinkState { connecting, connected, reconnecting, failed, disconnected }

sealed class RtcEvent {
  const RtcEvent();
}

class RtcJoined extends RtcEvent {
  const RtcJoined();
}

class RtcRemoteJoined extends RtcEvent {
  const RtcRemoteJoined(this.uid);
  final int uid;
}

class RtcRemoteOffline extends RtcEvent {
  const RtcRemoteOffline(this.uid, {this.dropped = false});
  final int uid;

  /// True when the peer was lost (network) rather than leaving on purpose.
  final bool dropped;
}

/// Why the engine's connection state changed, reduced to what the call state
/// machine acts on so it does not depend on Agora types.
enum RtcLinkReason {
  /// The server removed us from the channel (it bans the channel once the call
  /// ended server-side).
  bannedByServer,
  invalidToken,
  tokenExpired,
  rejectedByServer,

  /// We left the channel ourselves.
  leftChannel,

  /// The network connection was lost.
  lost,
  other,
}

class RtcLinkChanged extends RtcEvent {
  const RtcLinkChanged(this.state, {this.reason = RtcLinkReason.other});
  final RtcLinkState state;
  final RtcLinkReason reason;
}

class RtcTokenWillExpire extends RtcEvent {
  const RtcTokenWillExpire();
}

/// The token already expired (Agora `onRequestToken`).
class RtcTokenExpired extends RtcEvent {
  const RtcTokenExpired();
}

class RtcFailure extends RtcEvent {
  const RtcFailure(this.message);
  final String message;
}

/// Seam over `agora_rtc_engine` so the call state machine can be unit tested
/// with a fake. One instance serves exactly one call.
abstract class RtcEngineGateway {
  Stream<RtcEvent> get events;

  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
  });
  Future<void> setMuted(bool muted);
  Future<void> setCameraOff(bool off);
  Future<void> setSpeakerphone(bool on);
  Future<void> switchCamera();
  Future<void> renewToken(String token);
  Future<void> leave();
  Future<void> release();

  Widget localView();
  Widget remoteView({required int uid, required String channel});
}

typedef RtcEngineGatewayFactory = RtcEngineGateway Function();

final rtcEngineFactoryProvider = Provider<RtcEngineGatewayFactory>(
  (ref) =>
      () => AgoraRtcEngineGateway(),
);

class AgoraRtcEngineGateway implements RtcEngineGateway {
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
