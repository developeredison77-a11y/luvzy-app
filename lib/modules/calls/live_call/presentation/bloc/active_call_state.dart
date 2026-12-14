import 'package:equatable/equatable.dart';

import '../../../../../core/errors/failure.dart';
import '../../../domain/entities/call_gift.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/entities/gift_catalog_item.dart';

/// How close a paid call is to running out of coins (caller side).
enum CallTimeWarning { none, twoMinutes, oneMinute, thirtySeconds }

/// Where the gift catalog stands. It loads once gifts are on, and again when
/// the server says a gift or its price changed.
enum CallGiftCatalogStatus { idle, loading, loaded, failed }

/// The gift action in flight, if any.
enum CallGiftBusy { none, sending, requesting, responding, cancelling }

/// What the gift panel last learned; shown once per [CallGiftPanel.noticeSeq].
enum CallGiftNotice {
  none,

  /// The caller's gift went through (noticeGift = what was sent).
  sent,

  /// The callee received a gift (noticeGift = what arrived, when known).
  received,

  /// The caller has a new request from the callee (noticeCoins = asked).
  incomingRequest,

  /// The callee's request was declined.
  declined,

  /// The callee's request ran out of time.
  expired,

  /// The server accepted the callee's gift request.
  requested,

  /// The server accepted the callee's cancel of her request.
  cancelled,

  /// The server accepted the caller's decline of a request.
  youDeclined,
}

/// A control the engine refused; the screen says so once per
/// [ActiveCallLive.controlSeq]. The state has already been put back.
enum CallControlIssue {
  none,
  microphone,
  speaker,
  camera,
  flip,

  /// Turning the microphone on failed and access is not granted.
  microphonePermission,

  /// Turning the camera on failed and access is not granted.
  cameraPermission,
}

/// Gifts on the live call. Request, options and summary come from the
/// server's call payload; the rest is the bloc's own bookkeeping.
class CallGiftPanel extends Equatable {
  const CallGiftPanel({
    this.request,
    this.options,
    this.summary,
    this.busy = CallGiftBusy.none,
    this.failureMessage,
    this.failureKind,
    this.failureSeq = 0,
    this.notice = CallGiftNotice.none,
    this.noticeCoins = 0,
    this.noticeGift,
    this.noticeSeq = 0,
    this.catalog = const [],
    this.catalogStatus = CallGiftCatalogStatus.idle,
  });

  /// The pending request, if any (hidden once it ran out locally).
  final CallGiftRequest? request;
  final CallGiftOptions? options;
  final CallGiftSummary? summary;
  final CallGiftBusy busy;

  /// The server's message for the last failed gift action; null when it sent
  /// none (the page then shows generic text). Read it when [failureSeq]
  /// changes.
  final String? failureMessage;
  final FailureKind? failureKind;
  final int failureSeq;
  final CallGiftNotice notice;
  final int noticeCoins;

  /// The gift the [notice] is about (sent or received), when known.
  final CallGiftInfo? noticeGift;

  /// Counts up with every new [notice], so a page reacts exactly once.
  final int noticeSeq;

  /// The active gifts in the server's order; empty until [catalogStatus] is
  /// loaded.
  final List<GiftCatalogItem> catalog;
  final CallGiftCatalogStatus catalogStatus;

  bool get isBusy => busy != CallGiftBusy.none;

  @override
  List<Object?> get props => [
    request,
    options,
    summary,
    busy,
    failureMessage,
    failureKind,
    failureSeq,
    notice,
    noticeCoins,
    noticeGift,
    noticeSeq,
    catalog,
    catalogStatus,
  ];
}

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
  const ActiveCallStarting({
    required this.video,
    required this.speakerOn,
    this.muted = false,
    this.cameraOff = false,
  });

  final bool video;

  /// What the member picked while the call is being set up; it is applied
  /// when the channel is joined.
  final bool muted;
  final bool cameraOff;

  /// Loudspeaker (true) or earpiece (false).
  final bool speakerOn;

  @override
  bool get isActive => true;

  @override
  List<Object?> get props => [video, speakerOn, muted, cameraOff];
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
    this.remoteCameraOff = false,
    this.remoteMuted = false,
    this.controlIssue = CallControlIssue.none,
    this.controlSeq = 0,
    this.reconnecting = false,
    this.elapsedSeconds = 0,
    this.lowBalance = false,
    this.secondsRemaining,
    this.balance,
    this.engineRevision = 0,
    this.talkSecondsRemaining,
    this.timeWarning = CallTimeWarning.none,
    this.timeWarningAlert = 0,
    this.gift = const CallGiftPanel(),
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

  /// The other side turned their camera off.
  final bool remoteCameraOff;

  /// The other side muted their microphone.
  final bool remoteMuted;

  /// The last control the engine refused; read it when [controlSeq] changes.
  final CallControlIssue controlIssue;
  final int controlSeq;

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

  /// Gift request, options, totals and notices.
  final CallGiftPanel gift;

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
    remoteCameraOff,
    remoteMuted,
    controlIssue,
    controlSeq,
    reconnecting,
    elapsedSeconds,
    lowBalance,
    secondsRemaining,
    balance,
    engineRevision,
    talkSecondsRemaining,
    timeWarning,
    timeWarningAlert,
    gift,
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
    super.remoteCameraOff,
    super.remoteMuted,
    super.controlIssue,
    super.controlSeq,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
    super.gift,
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
    super.remoteCameraOff,
    super.remoteMuted,
    super.controlIssue,
    super.controlSeq,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
    super.gift,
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
    super.remoteCameraOff,
    super.remoteMuted,
    super.controlIssue,
    super.controlSeq,
    super.reconnecting,
    super.elapsedSeconds,
    super.lowBalance,
    super.secondsRemaining,
    super.balance,
    super.engineRevision,
    super.talkSecondsRemaining,
    super.timeWarning,
    super.timeWarningAlert,
    super.gift,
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
