import 'package:equatable/equatable.dart';

/// Which side stopped messages in a conversation.
enum ChatBlockedBy { me, them }

/// A message package a member can buy once the included messages are used
/// up (the server's price, never computed here).
class ChatExtensionOffer extends Equatable {
  const ChatExtensionOffer({
    required this.messages,
    required this.coins,
    required this.planName,
    required this.walletBalance,
  });

  final int messages;
  final int coins;
  final String planName;
  final int walletBalance;

  bool get affordable => walletBalance >= coins;

  @override
  List<Object?> get props => [messages, coins, planName, walletBalance];
}

/// What one message package costs right now (the price a send charges when
/// it has to buy a package).
class ChatMessagePackage extends Equatable {
  const ChatMessagePackage({required this.messages, required this.coins});

  final int messages;
  final int coins;

  @override
  List<Object?> get props => [messages, coins];
}

/// How many messages the viewer may still send, and whether messages are
/// blocked. Everything comes from the server.
class ChatAllowance extends Equatable {
  const ChatAllowance({
    required this.unlimited,
    required this.limitReached,
    required this.warningThreshold,
    required this.walletBalance,
    this.remaining,
    this.extension,
    this.package,
    this.canSend = true,
    this.blocked,
    this.chatOff,
  });

  /// Free and unlimited (hosts message for free).
  static const open = ChatAllowance(
    unlimited: true,
    limitReached: false,
    warningThreshold: 3,
    walletBalance: 0,
  );

  final bool unlimited;
  final int? remaining;
  final bool limitReached;
  final int warningThreshold;
  final int walletBalance;
  final ChatExtensionOffer? extension;
  final ChatMessagePackage? package;

  /// False while a messages block exists in either direction.
  final bool canSend;

  /// Who stopped messages in this conversation, if anyone.
  final ChatBlockedBy? blocked;

  /// Set when the host turned chat off: past messages stay readable but
  /// nobody can send. [ChatBlockedBy.me] means the viewer is that host.
  final ChatBlockedBy? chatOff;

  /// The viewer blocked messages from this member and can undo it.
  bool get blockedByMe => blocked == ChatBlockedBy.me;

  /// The viewer is the host who turned chat off.
  bool get chatOffByMe => chatOff == ChatBlockedBy.me;

  /// The viewer pays for messages (members who message for free have
  /// [unlimited]).
  bool get isMetered => !unlimited;

  /// Sending is not possible because the allowance is used up.
  bool get locked => isMetered && limitReached;

  bool get lowOnMessages =>
      isMetered &&
      !limitReached &&
      remaining != null &&
      remaining! <= warningThreshold;

  @override
  List<Object?> get props => [
    unlimited,
    remaining,
    limitReached,
    warningThreshold,
    walletBalance,
    extension,
    package,
    canSend,
    blocked,
    chatOff,
  ];
}
