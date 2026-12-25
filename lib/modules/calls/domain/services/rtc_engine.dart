/// The media engine of one call, reduced to what the call state machine acts
/// on, so it does not depend on Agora types and can be tested with a fake.
library;

enum RtcLinkState { connecting, connected, reconnecting, failed, disconnected }

sealed class RtcEvent {
  const RtcEvent();
}

/// We joined the channel; video views can be shown now.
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

/// Why the engine's connection state changed.
enum RtcLinkReason {
  /// The server removed us from the channel (it bans the channel once the
  /// call ended server-side).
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

/// An engine error, for diagnostics only (never shown to the member).
class RtcFailure extends RtcEvent {
  const RtcFailure(this.code);

  final String code;
}

/// The peer's camera went off (or back on).
class RtcRemoteVideoChanged extends RtcEvent {
  const RtcRemoteVideoChanged(this.uid, {required this.off});

  final int uid;
  final bool off;
}

/// The peer muted (or unmuted) their microphone.
class RtcRemoteAudioChanged extends RtcEvent {
  const RtcRemoteAudioChanged(this.uid, {required this.muted});

  final int uid;
  final bool muted;
}

/// The OS moved the audio to another output (a headset was plugged in,
/// Bluetooth connected, ...). [speaker] is true for the loudspeaker.
class RtcAudioRouteChanged extends RtcEvent {
  const RtcAudioRouteChanged({required this.speaker});

  final bool speaker;
}

/// The microphone state that is really being sent, when it differs from what
/// the member asked for (the engine refused the change after the join).
class RtcMuteStateChanged extends RtcEvent {
  const RtcMuteStateChanged({required this.muted});

  final bool muted;
}

/// Seam over the RTC SDK. One instance serves exactly one call.
abstract class RtcEngineGateway {
  Stream<RtcEvent> get events;

  /// Starts the local camera preview before any join (an outgoing video call
  /// while it rings). Needs only the public app id: no token, no channel, and
  /// nothing is sent. A later [join] reuses the same engine.
  Future<void> startPreview({required String appId, bool cameraOff = false});

  Future<void> join({
    required String appId,
    required String token,
    required String channel,
    required int uid,
    required bool video,
    bool muted = false,
    bool cameraOff = false,
    bool speakerOn = false,
  });

  /// The media toggles below throw when the engine refuses; the caller
  /// reverts its state. Before the join completes they only remember the
  /// wish, which is applied as soon as the channel is joined.
  Future<void> setMuted(bool muted);
  Future<void> setCameraOff(bool off);

  /// Loudspeaker (true) or earpiece (false); headsets are routed by the OS.
  Future<void> setSpeakerphone(bool on);
  Future<void> switchCamera();
  Future<void> renewToken(String token);

  /// Leaves and joins the same channel again (same uid and media options)
  /// with a fresh [token]: the way back once the engine gave up after its
  /// token expired.
  Future<void> rejoin(String token);
  Future<void> leave();
  Future<void> release();
}

/// Makes a fresh engine for each call.
typedef RtcEngineGatewayFactory = RtcEngineGateway Function();
