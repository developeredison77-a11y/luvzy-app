import 'package:equatable/equatable.dart';

import 'call_record.dart';

/// Who an outgoing call is placed to. Exactly one target is set.
class CallTarget extends Equatable {
  /// A host from the random-call profile list.
  const CallTarget.profile(String this.profileKey)
    : calleeId = null,
      random = false;

  /// A member by their user id (profile pages, chats).
  const CallTarget.callee(int this.calleeId)
    : profileKey = null,
      random = false;

  /// Any available host, chosen by the server.
  const CallTarget.random() : profileKey = null, calleeId = null, random = true;

  /// A host the server already matched (Random Call): a random call to this
  /// profile key, placed without a second confirmation.
  const CallTarget.randomMatch(String this.profileKey)
    : calleeId = null,
      random = true;

  final String? profileKey;
  final int? calleeId;
  final bool random;

  @override
  List<Object?> get props => [profileKey, calleeId, random];
}

/// Everything needed to offer and place an outgoing call. Other modules
/// build one (for example `StartCallRequest.callee(...)` on a member
/// profile) and hand it to the calls module's start flow.
///
/// [rate] is the host's coins per minute when the caller already knows it,
/// [balance] the member's coins when known. Both are only used to word the
/// confirmation and to offer coin packs early; the server decides and
/// charges.
class StartCallRequest extends Equatable {
  const StartCallRequest({
    required this.type,
    required this.target,
    this.peerName,
    this.peerPhoto,
    this.peerAge,
    this.rate,
    this.free = false,
    this.balance,
    this.preconfirmed = false,
  });

  /// A call to the member with user id [calleeId].
  StartCallRequest.callee(
    int calleeId, {
    required CallType type,
    String? peerName,
    String? peerPhoto,
    int? peerAge,
    int? rate,
    bool free = false,
    int? balance,
  }) : this(
         type: type,
         target: CallTarget.callee(calleeId),
         peerName: peerName,
         peerPhoto: peerPhoto,
         peerAge: peerAge,
         rate: rate,
         free: free,
         balance: balance,
       );

  /// A random call; the server picks the host.
  const StartCallRequest.random({CallType type = CallType.video, int? balance})
    : this(type: type, target: const CallTarget.random(), balance: balance);

  final CallType type;
  final CallTarget target;
  final String? peerName;
  final String? peerPhoto;
  final int? peerAge;
  final int? rate;

  /// The host takes this call without charge.
  final bool free;
  final int? balance;

  /// The member already confirmed (a Random Call countdown): the call is
  /// placed at once, with no confirmation sheet. The balance check against
  /// [rate] still applies.
  final bool preconfirmed;

  bool get isVideo => type == CallType.video;

  @override
  List<Object?> get props => [
    type,
    target,
    peerName,
    peerPhoto,
    peerAge,
    rate,
    free,
    balance,
    preconfirmed,
  ];
}
