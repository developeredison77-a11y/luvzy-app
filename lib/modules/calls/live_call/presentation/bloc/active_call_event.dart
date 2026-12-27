import 'package:equatable/equatable.dart';

import '../../../domain/entities/call_record.dart';
import '../../../domain/entities/call_target.dart';
import '../../../domain/entities/gift_catalog_item.dart';
import '../../../domain/services/rtc_engine.dart';

sealed class ActiveCallEvent extends Equatable {
  const ActiveCallEvent();

  @override
  List<Object?> get props => [];
}

/// The app started: listen for server-side call changes.
final class ActiveCallStarted extends ActiveCallEvent {
  const ActiveCallStarted();
}

/// The member wants to call someone. The bloc checks that calling is on
/// (and, when the caller knows both, that the balance covers the first
/// minute), then asks for confirmation.
final class OutgoingCallRequested extends ActiveCallEvent {
  const OutgoingCallRequested(this.request);

  final StartCallRequest request;

  @override
  List<Object?> get props => [request];
}

/// The member confirmed the call offered by [OutgoingCallRequested].
final class OutgoingCallConfirmed extends ActiveCallEvent {
  const OutgoingCallConfirmed();
}

/// The member closed the confirmation without calling.
final class OutgoingCallDismissed extends ActiveCallEvent {
  const OutgoingCallDismissed();
}

/// The callee accepts a ringing incoming [call].
final class IncomingCallAcceptRequested extends ActiveCallEvent {
  const IncomingCallAcceptRequested(this.call);

  final CallRecord call;

  @override
  List<Object?> get props => [call];
}

/// Local hang-up (End call button, system back).
final class ActiveCallHangUpRequested extends ActiveCallEvent {
  const ActiveCallHangUpRequested();
}

final class ActiveCallMuteToggled extends ActiveCallEvent {
  const ActiveCallMuteToggled();
}

final class ActiveCallSpeakerToggled extends ActiveCallEvent {
  const ActiveCallSpeakerToggled();
}

final class ActiveCallCameraToggled extends ActiveCallEvent {
  const ActiveCallCameraToggled();
}

final class ActiveCallCameraSwitched extends ActiveCallEvent {
  const ActiveCallCameraSwitched();
}

/// The live call screen has left; the next call starts clean.
final class ActiveCallReset extends ActiveCallEvent {
  const ActiveCallReset();
}

/// The member signed out or the session ended: hang up a running call, then
/// reset without a summary (there is nobody left to show it to).
final class ActiveCallSessionEnded extends ActiveCallEvent {
  const ActiveCallSessionEnded();
}

/// Open the system settings after microphone/camera access was turned off.
final class ActiveCallPermissionSettingsRequested extends ActiveCallEvent {
  const ActiveCallPermissionSettingsRequested();
}

// ---- Gifts (ignored while a gift action runs, when the call is not
// ongoing, or on the wrong side: only the caller sends, accepts and
// declines; only the callee requests and cancels) ----

/// The caller sends [gift] (at the catalog price he saw) to the callee.
final class CallGiftSendRequested extends ActiveCallEvent {
  const CallGiftSendRequested(this.gift);

  final GiftCatalogItem gift;

  @override
  List<Object?> get props => [gift];
}

/// The caller accepts request [requestId]: the gift as asked, nothing else.
final class CallGiftRequestAccepted extends ActiveCallEvent {
  const CallGiftRequestAccepted(this.requestId);

  final int requestId;

  @override
  List<Object?> get props => [requestId];
}

/// Load the gift catalog (again): the first time gifts are on, after a
/// failed load, and when the server said a gift or its price changed.
final class ActiveCallGiftCatalogRequested extends ActiveCallEvent {
  const ActiveCallGiftCatalogRequested();
}

/// The caller declines request [requestId].
final class CallGiftRequestDeclined extends ActiveCallEvent {
  const CallGiftRequestDeclined(this.requestId);

  final int requestId;

  @override
  List<Object?> get props => [requestId];
}

/// The callee asks the caller for [gift].
final class CallGiftRequestSubmitted extends ActiveCallEvent {
  const CallGiftRequestSubmitted(this.gift);

  final GiftCatalogItem gift;

  @override
  List<Object?> get props => [gift];
}

/// The callee withdraws her pending request [requestId].
final class CallGiftRequestCancelled extends ActiveCallEvent {
  const CallGiftRequestCancelled(this.requestId);

  final int requestId;

  @override
  List<Object?> get props => [requestId];
}

// ---- Raised by the bloc itself (timers, engine, realtime) ----

final class ActiveCallRingPollDue extends ActiveCallEvent {
  const ActiveCallRingPollDue();
}

final class ActiveCallTicked extends ActiveCallEvent {
  const ActiveCallTicked();
}

/// The screen asks for fresh billing, e.g. after the member came back from
/// buying coins. Sends one heartbeat when a paid call is running.
final class ActiveCallBalanceRefreshRequested extends ActiveCallEvent {
  const ActiveCallBalanceRefreshRequested();
}

final class ActiveCallHeartbeatDue extends ActiveCallEvent {
  const ActiveCallHeartbeatDue();
}

/// The paid time of low-balance call [callId] has run out.
final class ActiveCallExhaustionDue extends ActiveCallEvent {
  const ActiveCallExhaustionDue(this.callId);

  final int callId;

  @override
  List<Object?> get props => [callId];
}

final class ActiveCallPeerGraceExpired extends ActiveCallEvent {
  const ActiveCallPeerGraceExpired();
}

/// Retry number [attempt] of a failed token renewal.
final class ActiveCallTokenRenewalDue extends ActiveCallEvent {
  const ActiveCallTokenRenewalDue(this.attempt);

  final int attempt;

  @override
  List<Object?> get props => [attempt];
}

/// Next round of recovering from an expired media token.
final class ActiveCallTokenRecoveryDue extends ActiveCallEvent {
  const ActiveCallTokenRecoveryDue();

  @override
  List<Object?> get props => [];
}

/// The recovery window is over without the media link coming back.
final class ActiveCallTokenRecoveryExpired extends ActiveCallEvent {
  const ActiveCallTokenRecoveryExpired();

  @override
  List<Object?> get props => [];
}

final class ActiveCallRtcEventReceived extends ActiveCallEvent {
  const ActiveCallRtcEventReceived(this.event);

  final RtcEvent event;

  @override
  List<Object?> get props => [event];
}

/// The server says calls changed (realtime `calls`).
final class ActiveCallServerChanged extends ActiveCallEvent {
  const ActiveCallServerChanged();
}

/// Her gift cooldown on call [callId] should be over: fetch the call again.
final class ActiveCallGiftCooldownDue extends ActiveCallEvent {
  const ActiveCallGiftCooldownDue(this.callId);

  final int callId;

  @override
  List<Object?> get props => [callId];
}

/// Request [requestId] reached its expiry time.
final class ActiveCallGiftRequestExpiryDue extends ActiveCallEvent {
  const ActiveCallGiftRequestExpiryDue(this.requestId);

  final int requestId;

  @override
  List<Object?> get props => [requestId];
}
