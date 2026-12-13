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

/// What one message package costs right now (the price charged when the last
/// message of a pack is sent).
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
    this.nextChargeCoins,
    this.messagesUntilCharge,
    this.canAffordNextCharge,
    this.spendingPaused = false,
    this.packStartBlocked = false,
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

  /// Coins the pack's last message will charge (the server's price), when
  /// the viewer is working through a pack.
  final int? nextChargeCoins;

  /// Messages the viewer can send before that charging message.
  final int? messagesUntilCharge;

  /// Whether the balance covers [nextChargeCoins] right now.
  final bool? canAffordNextCharge;

  /// Coin spending is paused on the viewer's account (a payment review):
  /// adding coins would not let the pack's charge through.
  final bool spendingPaused;

  /// The server refuses to start a new pack for this viewer (coin spending
  /// is paused): with no open pack nothing can be sent.
  final bool packStartBlocked;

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

  /// The next pack's charge is not covered by the balance, so the viewer has
  /// to add coins before the message that completes the pack can be sent.
  bool get needsRecharge =>
      isMetered &&
      !spendingPaused &&
      nextChargeCoins != null &&
      canAffordNextCharge == false;

  /// The pack's charge is held back by the spending pause, not the balance.
  bool get chargePaused =>
      isMetered && spendingPaused && nextChargeCoins != null;

  /// A new pack cannot start: nothing is left to send and coins cannot help.
  bool get startBlocked =>
      isMetered && packStartBlocked && (remaining ?? 0) <= 0;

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
    nextChargeCoins,
    messagesUntilCharge,
    canAffordNextCharge,
    spendingPaused,
    packStartBlocked,
    canSend,
    blocked,
    chatOff,
  ];
}
