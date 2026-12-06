import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';

/// How close a paid call is to running out of coins (caller side).
enum CallTimeWarning { none, twoMinutes, oneMinute, thirtySeconds }

/// The member's one call. App-scoped: it outlives every screen.
sealed class ActiveCallState extends Equatable {
  const ActiveCallState();

  /// A call is being placed, rings, runs or is ending. While true the live
  /// call screen must stay reachable and incoming calls are not polled.
  bool get isActive => false;

  @override
  List<Object?> get props => [];
}

/// No call.
final class ActiveCallIdle extends ActiveCallState {
  const ActiveCallIdle();
}

/// Checking that calling is on before offering [request].
final class ActiveCallPreparing extends ActiveCallState {
  const ActiveCallPreparing(this.request);

  final StartCallRequest request;

  @override
  List<Object?> get props => [request];
}

/// Waiting for the member to confirm [request].
final class ActiveCallAwaitingConfirmation extends ActiveCallState {
  const ActiveCallAwaitingConfirmation(this.request);

  final StartCallRequest request;

  @override
  List<Object?> get props => [request];
}

/// Permissions granted; the call is being created (outgoing) or accepted
/// (incoming) on the server. Nothing is known about the call yet.
final class ActiveCallStarting extends ActiveCallState {
  const ActiveCallStarting({required this.video, required this.speakerOn});

  final bool video;

  /// Loudspeaker (true) or earpiece (false).
  final bool speakerOn;

  @override
  bool get isActive => true;

  @override
  List<Object?> get props => [video, speakerOn];
}

/// A call the server knows: ringing, running or being ended.
sealed class ActiveCallLive extends ActiveCallState {
  const ActiveCallLive({
    required this.call,
    required this.rtc,
    this.muted = false,
    this.cameraOff = false,
    this.speakerOn = false,
    this.remoteUid,
    this.reconnecting = false,
    this.elapsedSeconds = 0,
    this.lowBalance = false,
    this.secondsRemaining,
    this.balance,
    this.engineRevision = 0,
    this.talkSecondsRemaining,
    this.timeWarning = CallTimeWarning.none,
    this.timeWarningAlert = 0,
  });

  /// Null only while ending a call that was never created.
  final CallRecord? call;
  final RtcCredentials? rtc;
  final bool muted;
  final bool cameraOff;

  /// Loudspeaker (true) or earpiece (false); headsets are routed by the OS.
  final bool speakerOn;

  /// The other side's media uid once they joined the channel.
  final int? remoteUid;

  /// Our own link or the other side is reconnecting.
  final bool reconnecting;
  final int elapsedSeconds;

  /// The server says the balance cannot pay the next minute.
  final bool lowBalance;

  /// Paid seconds left as last reported by the server, counted down.
  final int? secondsRemaining;

  /// Caller's coin balance as last reported by the server.
  final int? balance;

  /// Changes when the media engine has new views to show.
  final int engineRevision;

  /// Whole talk time the balance covers, as last reported, counted down.
  /// Null when the server does not report it or the call is not billed to us.
  final int? talkSecondsRemaining;

  /// Current warning stage; stays set while the stage applies.
  final CallTimeWarning timeWarning;

  /// Counts up each time a warning stage is newly reached, so a screen can
  /// alert exactly once per stage.
  final int timeWarningAlert;

  @override
  bool get isActive => true;

  @override
  List<Object?> get props => [
    call,
    rtc,
    muted,
    cameraOff,
    speakerOn,
    remoteUid,
    reconnecting,
    elapsedSeconds,
    lowBalance,
    secondsRemaining,
    balance,
    engineRevision,
    talkSecondsRemaining,
    timeWarning,
    timeWarningAlert,
  ];
}

/// An outgoing call waits for the other side to answer.
final class ActiveCallRinging extends ActiveCallLive {
  const ActiveCallRinging({
    required CallRecord super.call,
    required super.rtc,
    super.muted,
    super.cameraOff,
    super.speakerOn,
    super.remoteUid,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
  });
}

/// The call was answered and runs.
final class ActiveCallOngoing extends ActiveCallLive {
  const ActiveCallOngoing({
    required CallRecord super.call,
    required super.rtc,
    super.muted,
    super.cameraOff,
    super.speakerOn,
    super.remoteUid,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
  });
}

/// The call is being ended (server told, engine released).
final class ActiveCallEnding extends ActiveCallLive {
  const ActiveCallEnding({
    required super.call,
    required super.rtc,
    super.muted,
    super.cameraOff,
    super.speakerOn,
    super.remoteUid,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
  });
}

/// The call is over. [reason] is null after a local hang-up.
final class ActiveCallEnded extends ActiveCallState {
  const ActiveCallEnded({this.call, this.reason});

  final CallRecord? call;
  final CallEndReason? reason;

  @override
  List<Object?> get props => [call, reason];
}

/// A call could not be started or accepted; nothing is left running.
final class ActiveCallStartFailed extends ActiveCallState {
  const ActiveCallStartFailed({
    required this.reason,
    required this.video,
    this.failure,
    this.requiredCoins,
    this.balance,
    this.incomingCallId,
  });

  final CallStartFailureReason reason;
  final bool video;

  /// The server's answer, when the server refused.
  final Failure? failure;
  final int? requiredCoins;
  final int? balance;

  /// The incoming call that could not be accepted, so it can ring again.
  final int? incomingCallId;

  @override
  List<Object?> get props => [
    reason,
    video,
    failure,
    requiredCoins,
    balance,
    incomingCallId,
  ];
}
