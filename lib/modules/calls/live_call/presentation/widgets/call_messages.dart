import '../../../../../core/text/text.dart';
import '../../../domain/entities/call_outcomes.dart';
import '../../../domain/entities/call_record.dart';

extension CallMessages on AppText {
  /// The one-time message for a call that ended for [reason]; null when the
  /// member hung up.
  String? callEndMessage(CallEndReason? reason, CallRecord? call) {
    final peer = call?.peer.name ?? '';
    final name = peer.trim().isEmpty ? callsLiveOtherPerson : peer;
    return switch (reason) {
      null => null,
      CallEndReason.balanceRanOut => callsEndBalanceRanOut,
      CallEndReason.callEnded => callsEndEndedByBalance,
      CallEndReason.connectionLost => callsEndConnectionLost,
      CallEndReason.noAnswer => callsSessionNoAnswerMessage(name),
      CallEndReason.declined => callsEndDeclined(name),
      CallEndReason.cancelled => callsSessionCancelledMine,
      CallEndReason.notConnected => callsEndNotConnected,
      CallEndReason.peerUnavailable => callsEndPeerUnavailable(name),
      CallEndReason.failed => callsEndFailed,
      CallEndReason.generic => callsEndGeneric,
      CallEndReason.peerLeft => callsSessionEndedByPeerLeft,
      CallEndReason.peerEnded => callsEndPeerEnded(name),
      CallEndReason.connectFailed => callsErrorConnectFailed,
      CallEndReason.sessionExpired => callsErrorSessionExpired,
      CallEndReason.adminEnded => callsEndAdminEnded,
    };
  }
}
