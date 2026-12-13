import 'package:equatable/equatable.dart';

/// Where the running call is, as far as the system side (notification,
/// Picture-in-Picture) cares.
enum OngoingCallPhase { none, ringing, ongoing, ending }

/// What the member asked for from outside the app UI (notification or
/// Picture-in-Picture actions). Mute and camera are set-actions: repeating
/// one is harmless.
enum CallControlAction { hangUp, mute, unmute, cameraOff, cameraOn }

/// Where "minimize" put the call.
enum CallMinimizeResult { pictureInPicture, background, unavailable }

/// What the system side shows about the running call.
class OngoingCallSnapshot extends Equatable {
  const OngoingCallSnapshot({
    required this.phase,
    required this.video,
    required this.muted,
    required this.cameraOff,
    required this.peerName,
    this.ongoingSince,
  });

  /// No call: the system side clears whatever it shows.
  static const none = OngoingCallSnapshot(
    phase: OngoingCallPhase.none,
    video: false,
    muted: false,
    cameraOff: false,
    peerName: '',
  );

  final OngoingCallPhase phase;
  final bool video;
  final bool muted;
  final bool cameraOff;
  final String peerName;

  /// When the call was answered, for the notification chronometer.
  final DateTime? ongoingSince;

  @override
  List<Object?> get props => [
    phase,
    video,
    muted,
    cameraOff,
    peerName,
    ongoingSince,
  ];
}

/// What this device can do for Picture-in-Picture.
class CallPipStatus extends Equatable {
  const CallPipStatus({
    required this.available,
    required this.pipSupported,
    required this.inPip,
  });

  /// Off Android, or when the channel failed.
  static const unavailable = CallPipStatus(
    available: false,
    pipSupported: false,
    inPip: false,
  );

  /// The platform can minimize a call at all (Android: to Picture-in-Picture
  /// or, failing that, to the background).
  final bool available;

  /// The window can turn into Picture-in-Picture right now.
  final bool pipSupported;
  final bool inPip;

  @override
  List<Object?> get props => [available, pipSupported, inPip];
}

/// The app window entered or left Picture-in-Picture. [dismissed] is true
/// when the member closed the floating window instead of expanding it.
class CallPipChange extends Equatable {
  const CallPipChange({required this.inPip, required this.dismissed});

  final bool inPip;
  final bool dismissed;

  @override
  List<Object?> get props => [inPip, dismissed];
}
